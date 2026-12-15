import Combine
import Foundation

/// The pet's view of Orca: which agents wait and how the cat should look.
/// The app calls `start()`; tests call `refresh()` directly.
@MainActor
public final class PetModel: ObservableObject {
    @Published public private(set) var mood: PetMood = .napping
    @Published public private(set) var waiting: [WaitingAgent] = []

    private let client: OrcaClient
    private var isRefreshing = false
    private var timer: Timer?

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

    /// Asks Orca to show `agent`. Never sends the agent any input.
    public func show(_ agent: WaitingAgent) async {
        await client.show(agent)
    }

    /// Polls now and then every `interval` seconds.
    public func start(interval: TimeInterval = 3) {
        stop()
        Task { await refresh() }
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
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
