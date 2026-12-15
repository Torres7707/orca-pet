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

    /// Asks Orca to show `agent`, as closely as the CLI allows, then brings
    /// Orca's main window forward. Best effort: a failed step is skipped.
    ///
    /// - Terminal agent: switch to its terminal tab.
    /// - Chat agent, or a terminal agent whose terminal is gone: open its git
    ///   worktree. The CLI cannot focus one chat tab yet.
    /// - Folder workspace: the CLI cannot open these yet, so only the window.
    public func show(_ agent: WaitingAgent) async {
        if await switchToTerminal(of: agent) == false, !agent.isInFolderWorkspace, !agent.worktreeId.isEmpty {
            _ = try? await call(["worktree", "activate", "--worktree", "id:\(agent.worktreeId)", "--json"]) as Ignored
        }
        _ = try? await call(["window", "focus", "main", "--json"]) as Ignored
    }

    /// Returns true when Orca accepted the switch.
    private func switchToTerminal(of agent: WaitingAgent) async -> Bool {
        guard agent.kind != .chat, let paneKey = agent.paneKey else { return false }
        let parts = paneKey.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2,
              let list = try? await call(["terminal", "list", "--json"]) as TerminalList,
              let terminal = list.terminals.first(where: { $0.tabId == parts[0] && $0.leafId == parts[1] })
        else { return false }
        return (try? await call(["terminal", "switch", "--terminal", terminal.handle, "--json"]) as Ignored) != nil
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

/// A result we only need to know succeeded.
private struct Ignored: Decodable {}

private struct TerminalList: Decodable {
    struct Terminal: Decodable {
        let handle: String
        let tabId: String?
        let leafId: String?
    }

    let terminals: [Terminal]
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
