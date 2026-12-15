import Combine
import Foundation

/// The pet's view of Orca: which agents wait and how the cat should look.
/// The app calls `start()`; tests call `refresh()` directly.
@MainActor
public final class PetModel: ObservableObject {
    @Published public private(set) var mood: PetMood = .napping
    @Published public private(set) var waiting: [WaitingAgent] = []
    /// The bots' Needs you items the owner hasn't snoozed, waiting longest first.
    @Published public private(set) var botItems: [BotItem] = []
    /// Bots whose items the last poll could not read, by name.
    @Published public private(set) var unreadBots: [String] = []
    /// Whether the last bot read could not get `orca bot list`; `botItems`
    /// and `unreadBots` are then from the last good read, for at most
    /// `botListGrace` seconds after it.
    @Published public private(set) var botListUnread = false
    @Published public private(set) var isVisible = true
    /// A short message to show near the cat, or nil.
    @Published public private(set) var notice: String?
    /// When the snooze ends, or nil when the cat is not snoozed.
    @Published public private(set) var snoozedUntil: Date?
    /// Why the last poll failed, or nil when it worked.
    @Published public private(set) var offlineReason: OfflineReason?

    private let client: OrcaClient
    private var isRefreshing = false
    /// Whether a bot read is out. Only one runs at a time.
    private var isReadingBots = false
    /// Bumped when the cat goes offline. A bot read notes it before it starts,
    /// so an answer asked for before the cat went offline is dropped, even if
    /// it arrives after Orca is back.
    private var botGeneration = 0
    /// When a bot read last got `orca bot list`, or nil if none has yet.
    private var lastBotListAt: Date?

    /// Seconds the last bot items are kept while `orca bot list` keeps failing,
    /// so a stale badge can't keep the cat awake for good.
    static let botListGrace: TimeInterval = 60
    private var timer: PollTimer?
    private var noticeTimer: PollTimer?
    private var snoozeTimer: PollTimer?
    /// Counts `show(_:)` calls, so a slow answer to an earlier click is dropped.
    private var showRequest = 0
    private var power = PowerState()

    static let activePollInterval: TimeInterval = 3
    static let idlePollInterval: TimeInterval = 30
    /// Seconds a notice stays near the cat.
    static let noticeDuration: TimeInterval = 4

    private let scheduler: PollScheduler
    private let now: @MainActor () -> Date

    public init(
        client: OrcaClient,
        scheduler: PollScheduler = RunLoopPollScheduler(),
        now: @escaping @MainActor () -> Date = Date.init
    ) {
        self.client = client
        self.scheduler = scheduler
        self.now = now
    }

    /// Polls Orca once: the agents, then the bots. The agents are published
    /// as soon as `orca agent list` answers. The bots are read apart, one read
    /// at a time: a slow bot holds back neither the agents nor the next poll,
    /// and the badge follows when it answers. `refresh()` returns when the
    /// bot read it started is done, or at once if a poll is already running,
    /// the cat is snoozed, or another bot read is still out.
    public func refresh() async {
        guard !isRefreshing, !isSnoozed else { return }
        isRefreshing = true
        do {
            waiting = try await client.waitingAgents()
            offlineReason = nil
            updateMood()
        } catch {
            waiting = []
            botItems = []
            unreadBots = []
            botListUnread = false
            lastBotListAt = nil
            botGeneration += 1
            mood = .offline
            offlineReason = OfflineReason(error)
            isRefreshing = false
            return
        }
        isRefreshing = false

        guard !isReadingBots else { return }
        isReadingBots = true
        let generation = botGeneration
        let needs = await client.botNeeds(now: now())
        isReadingBots = false
        // The cat went offline meanwhile: this answer is older than what it shows.
        guard generation == botGeneration else { return }
        if needs.listUnread {
            botListUnread = true
            // Keep the last badge through a few bad answers, but not for good.
            let fresh = lastBotListAt.map { now().timeIntervalSince($0) <= Self.botListGrace } ?? false
            if !fresh {
                botItems = []
                unreadBots = []
            }
        } else {
            botItems = needs.items
            unreadBots = needs.unreadBots
            botListUnread = false
            lastBotListAt = now()
        }
        updateMood()
    }

    /// The mood from the latest agents and bot items, while Orca answers.
    private func updateMood() {
        mood = waiting.isEmpty && botItems.isEmpty
            ? .napping
            : .alert(agents: waiting.count, botItems: botItems.count)
    }

    /// Seconds between redraws of the cat, or nil when it should not redraw
    /// at all because nobody can see it.
    public var frameInterval: TimeInterval? {
        guard isVisible, !isSnoozed else { return nil }
        switch mood {
        case .alert: return 1.0 / 30.0
        case .napping, .offline: return 0.25
        }
    }

    /// Whether any part of the cat is on screen. The app sets this from the
    /// panel's occlusion state, which covers other Spaces and full-screen apps.
    public func setVisible(_ visible: Bool) {
        isVisible = visible
    }

    /// Seconds between polls: slower while the screens sleep or the session
    /// is locked, since nobody can see the cat then.
    public var pollInterval: TimeInterval {
        power.isIdle ? Self.idlePollInterval : Self.activePollInterval
    }

    /// The app forwards workspace notifications here. Polling slows while the
    /// screens sleep or the session is inactive, and speeds up only when both
    /// are back (screens can wake on the lock screen). Coming back polls at once.
    /// Any event after the snooze should have ended ends it.
    public func handle(_ event: PowerEvent) async {
        let wasIdle = power.isIdle
        power.apply(event)
        // The end-of-snooze timer can fire late after the Mac sleeps.
        if let snoozedUntil, now() >= snoozedUntil {
            await resume()
            return
        }
        guard power.isIdle != wasIdle else { return }
        if timer != nil { schedule() }
        if !power.isIdle { await refresh() }
    }

    /// Whether the owner has snoozed the cat: it is hidden and nothing runs.
    public var isSnoozed: Bool { snoozedUntil != nil }

    /// Hides the cat and stops polling for `duration` seconds. Snoozing again
    /// replaces the earlier snooze.
    public func snooze(for duration: TimeInterval) {
        stop()
        // The cat is hidden, so a notice beside it would float alone.
        clearNotice()
        snoozeTimer?.cancel()
        snoozedUntil = now().addingTimeInterval(duration)
        snoozeTimer = scheduler.every(duration) { [weak self] in
            Task { await self?.resume() }
        }
    }

    /// Time left in the snooze, in whole minutes rounded up, for the menu
    /// bar item; nil when the cat is not snoozed.
    public var snoozeTimeLeftText: String? {
        guard let snoozedUntil else { return nil }
        let minutes = max(1, Int((snoozedUntil.timeIntervalSince(now()) / 60).rounded(.up)))
        return "还剩 \(minutes) 分钟 / \(minutes) min left"
    }

    /// Ends the snooze: the cat comes back and polls at once.
    public func resume() async {
        guard isSnoozed else { return }
        snoozeTimer?.cancel()
        snoozeTimer = nil
        snoozedUntil = nil
        schedule()
        await refresh()
    }

    /// Asks Orca to show `agent`. Never sends the agent any input.
    /// If a step fails, `notice` says so for a few seconds, unless the cat was
    /// snoozed meanwhile or a later `show` call started since. Polling goes on.
    public func show(_ agent: WaitingAgent) async {
        await showing { await self.client.show(agent) }
    }

    /// Asks Orca to show the chat of a bot's Needs you item, with the same
    /// notice rules as an agent. Never answers or changes the item.
    public func show(_ item: BotItem) async {
        await showing { await self.client.show(item) }
    }

    private func showing(_ jump: () async -> ShowFailure?) async {
        showRequest += 1
        let request = showRequest
        clearNotice()
        guard let failure = await jump(), request == showRequest, !isSnoozed else { return }
        notice = failure.message
        // A repeating timer cancelled at its first tick, so the notice needs no second seam.
        noticeTimer = scheduler.every(Self.noticeDuration) { [weak self] in self?.clearNotice() }
    }

    private func clearNotice() {
        noticeTimer?.cancel()
        noticeTimer = nil
        notice = nil
    }

    /// Polls now and then every `pollInterval` seconds. `power` is the state
    /// at launch, so a login item started on the lock screen polls slowly.
    public func start(power: PowerState = PowerState()) {
        self.power = power
        Task { await refresh() }
        schedule()
    }

    private func schedule() {
        stop()
        timer = scheduler.every(pollInterval) { [weak self] in
            Task { await self?.refresh() }
        }
    }

    /// Cancels the poll timer. A snooze keeps its end timer, so the cat is
    /// never left hidden with nothing to bring it back.
    public func stop() {
        timer?.cancel()
        timer = nil
    }
}
