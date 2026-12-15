import Combine
import Foundation

/// The pet's view of Orca: which agents wait and how the cat should look.
/// The app calls `start()`; tests call `refresh()` directly.
@MainActor
public final class PetModel: ObservableObject {
    @Published public private(set) var mood: PetMood = .napping
    @Published public private(set) var waiting: [WaitingAgent] = []
    @Published public private(set) var isVisible = true
    /// A short message to show near the cat, or nil.
    @Published public private(set) var notice: String?

    private let client: OrcaClient
    private var isRefreshing = false
    private var timer: PollTimer?
    private var noticeTimer: PollTimer?
    private var power = PowerState()

    static let activePollInterval: TimeInterval = 3
    static let idlePollInterval: TimeInterval = 30
    /// Seconds a notice stays near the cat.
    static let noticeDuration: TimeInterval = 4

    private let scheduler: PollScheduler

    public init(client: OrcaClient, scheduler: PollScheduler = RunLoopPollScheduler()) {
        self.client = client
        self.scheduler = scheduler
    }

    /// Polls Orca once. Returns at once if a poll is already running.
    public func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let agents = try await client.waitingAgents()
            waiting = agents
            mood = agents.isEmpty ? .napping : .alert(agents.count)
        } catch {
            waiting = []
            mood = .offline
        }
    }

    /// Seconds between redraws of the cat, or nil when it should not redraw
    /// at all because nobody can see it.
    public var frameInterval: TimeInterval? {
        guard isVisible else { return nil }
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
    public func handle(_ event: PowerEvent) async {
        let wasIdle = power.isIdle
        power.apply(event)
        guard power.isIdle != wasIdle else { return }
        if timer != nil { schedule() }
        if !power.isIdle { await refresh() }
    }

    /// Asks Orca to show `agent`. Never sends the agent any input.
    /// If a step fails, `notice` says so for a few seconds. Polling goes on.
    public func show(_ agent: WaitingAgent) async {
        clearNotice()
        guard let failure = await client.show(agent) else { return }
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

    public func stop() {
        timer?.cancel()
        timer = nil
    }
}
