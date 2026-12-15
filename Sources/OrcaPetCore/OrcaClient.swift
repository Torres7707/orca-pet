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

    /// Asks Orca to show `agent` (see `WaitingAgent.ShowAction`), then brings
    /// Orca's main window forward. A failed step does not stop later ones:
    /// a terminal agent whose tab can't be switched to falls back to its git
    /// worktree. Returns the first step that failed, so the owner can be told.
    @discardableResult
    public func show(_ agent: WaitingAgent) async -> ShowFailure? {
        var failure: ShowFailure?
        var openWorktree = agent.showAction == .openWorktree
        if agent.showAction == .switchToTerminal {
            do {
                try await switchToTerminal(of: agent)
            } catch {
                failure = ShowFailure(step: .switchToTerminal, reason: Self.reason(for: error))
                openWorktree = !agent.isInFolderWorkspace && !agent.worktreeId.isEmpty
            }
        }
        if openWorktree {
            do {
                _ = try await call(["worktree", "activate", "--worktree", "id:\(agent.worktreeId)", "--json"]) as Ignored
            } catch {
                failure = failure ?? ShowFailure(step: .openWorktree, reason: Self.reason(for: error))
            }
        }
        _ = try? await call(["window", "focus", "main", "--json"]) as Ignored
        return failure
    }

    private func switchToTerminal(of agent: WaitingAgent) async throws {
        guard let pane = agent.terminalPane else { return }
        let list: TerminalList = try await call(["terminal", "list", "--json"])
        guard let terminal = list.terminals.first(where: { $0.tabId == pane.tabId && $0.leafId == pane.leafId }) else {
            throw TerminalGone()
        }
        _ = try await call(["terminal", "switch", "--terminal", terminal.handle, "--json"]) as Ignored
    }

    private struct TerminalGone: Error {}

    /// Widest reason in the notice, in columns: about two lines of the bubble.
    private static let reasonWidth = 100

    private static func reason(for error: Error) -> String {
        switch error {
        case OrcaError.cli(let code, let message):
            return message.oneLine(maxWidth: reasonWidth) ?? code
        case OrcaError.cliNotFound(_): return "找不到 orca 命令 / orca CLI not found"
        case OrcaError.cliUnlaunchable: return "orca 无法启动 / orca could not start"
        case OrcaError.timedOut: return "orca 没有响应 / orca timed out"
        case OrcaError.exitStatus(let status): return "orca 退出码 \(status) / orca exited with \(status)"
        case OrcaError.unreadableOutput: return "看不懂 orca 的输出 / Unreadable orca output"
        case is TerminalGone: return "找不到它的终端 / Its terminal is gone"
        default: return "出错了 / Something went wrong: \(error)"
        }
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
        throw OrcaError.cli(code: envelope.error?.code ?? "unknown", message: envelope.error?.readableMessage ?? "")
    }
}

// MARK: - Wire format

private struct Envelope<Result: Decodable>: Decodable {
    struct Failure: Decodable {
        struct Details: Decodable {
            let nextSteps: [String]?
        }

        let code: String?
        let message: String?
        let data: Details?

        /// Orca often repeats the code as the message and puts the
        /// explanation in `data.nextSteps`; prefer that explanation then.
        var readableMessage: String? {
            let message = message ?? ""
            guard message.isEmpty || message == code, let next = data?.nextSteps?.first, !next.isEmpty else {
                return message
            }
            return next
        }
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
