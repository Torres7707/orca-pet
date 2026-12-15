import Combine
import Foundation

/// The pet's view of Orca: which agents wait and how the cat should look.
/// The app calls `start()`; tests call `refresh()` directly.
@MainActor
public final class PetModel: ObservableObject {
    @Published public private(set) var mood: PetMood = .napping
    @Published public private(set) var waiting: [WaitingAgent] = []
    @Published public private(set) var isVisible = true

    private let client: OrcaClient
    private var isRefreshing = false
    private var timer: Timer?
    private var isScreenAsleep = false

    static let awakePollInterval: TimeInterval = 3
    static let asleepPollInterval: TimeInterval = 30

    public init(client: OrcaClient) {
        self.client = client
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

    /// Seconds between polls: slower while the screen sleeps or the session
    /// is locked, since nobody can see the cat then.
    public var pollInterval: TimeInterval {
        isScreenAsleep ? Self.asleepPollInterval : Self.awakePollInterval
    }

    /// The app calls this when the screens sleep or wake, or the user session
    /// is locked or unlocked. Waking polls at once so the cat is current.
    public func setScreenAsleep(_ asleep: Bool) async {
        guard asleep != isScreenAsleep else { return }
        isScreenAsleep = asleep
        if timer != nil { schedule() }
        if !asleep { await refresh() }
    }

    /// Asks Orca to show `agent`. Never sends the agent any input.
    public func show(_ agent: WaitingAgent) async {
        await client.show(agent)
    }

    /// Polls now and then every `pollInterval` seconds.
    public func start() {
        Task { await refresh() }
        schedule()
    }

    private func schedule() {
        stop()
        let timer = Timer(timeInterval: pollInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }
}
