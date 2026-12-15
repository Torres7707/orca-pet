import Foundation

/// Reads agent status from Orca and asks Orca to show an agent.
/// Read-only toward agents: it never sends input to one.
public struct OrcaClient: Sendable {
    private let runner: CommandRunner

    public init(runner: CommandRunner) {
        self.runner = runner
    }

    /// Agents waiting for the owner, the one waiting longest first.
    public func waitingAgents() async throws -> [WaitingAgent] {
        let list: AgentList = try await call(["agent", "list", "--json"])
        return list.agents
            .compactMap(\.waitingAgent)
            .sorted { $0.updatedAt < $1.updatedAt }
    }

    // MARK: - Plumbing

    func call<Result: Decodable>(_ arguments: [String]) async throws -> Result {
        let data = try await runner.run(arguments)
        let envelope: Envelope<Result>
        do {
            envelope = try JSONDecoder().decode(Envelope<Result>.self, from: data)
        } catch {
            throw OrcaError.unreadableOutput
        }
        if envelope.ok, let result = envelope.result {
            return result
        }
        throw OrcaError.cli(code: envelope.error?.code ?? "unknown", message: envelope.error?.message ?? "")
    }
}

// MARK: - Wire format

private struct Envelope<Result: Decodable>: Decodable {
    struct Failure: Decodable {
        let code: String?
        let message: String?
    }

    let ok: Bool
    let result: Result?
    let error: Failure?
}

private struct AgentList: Decodable {
    let agents: [AgentRow]
}

private struct AgentRow: Decodable {
    let orcaSessionId: String
    let kind: String?
    let state: String?
    let title: String?
    let workspace: String?
    let repo: String?
    let worktreeId: String?
    let paneKey: String?
    let lastAssistantMessage: String?
    let updatedAt: Double?

    var waitingAgent: WaitingAgent? {
        guard let state = state.flatMap(WaitingAgent.State.init(rawValue:)) else { return nil }
        let kind: WaitingAgent.Kind
        switch self.kind {
        case "chat": kind = .chat
        case "terminal": kind = .terminal
        default: kind = .other(self.kind ?? "")
        }
        return WaitingAgent(
            orcaSessionId: orcaSessionId,
            kind: kind,
            state: state,
            title: title ?? "",
            workspace: workspace ?? "",
            repo: repo,
            worktreeId: worktreeId ?? "",
            paneKey: paneKey,
            lastAssistantMessage: lastAssistantMessage,
            updatedAt: updatedAt ?? 0
        )
    }
}
