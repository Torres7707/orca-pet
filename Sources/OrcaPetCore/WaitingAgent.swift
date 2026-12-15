/// An Orca agent that needs the owner: it is showing a permission prompt or
/// asking for input (`blocked` or `waiting` in `orca agent list`).
public struct WaitingAgent: Equatable, Sendable, Identifiable {
    public enum Kind: Equatable, Sendable {
        case chat
        case terminal
        case other(String)
    }

    public enum State: String, Equatable, Sendable {
        case blocked
        case waiting
    }

    public var id: String { orcaSessionId }
    public let orcaSessionId: String
    public let kind: Kind
    public let state: State
    public let title: String
    public let workspace: String
    public let repo: String?
    public let worktreeId: String
    public let paneKey: String?
    public let lastAssistantMessage: String?
    /// Last status change, in milliseconds since 1970.
    public let updatedAt: Double

    public init(
        orcaSessionId: String, kind: Kind, state: State, title: String, workspace: String,
        repo: String?, worktreeId: String, paneKey: String?, lastAssistantMessage: String?, updatedAt: Double
    ) {
        self.orcaSessionId = orcaSessionId
        self.kind = kind
        self.state = state
        self.title = title
        self.workspace = workspace
        self.repo = repo
        self.worktreeId = worktreeId
        self.paneKey = paneKey
        self.lastAssistantMessage = lastAssistantMessage
        self.updatedAt = updatedAt
    }

    /// Folder workspaces have IDs like `folder:<id>`; git worktrees `<repoId>::<path>`.
    public var isInFolderWorkspace: Bool { worktreeId.hasPrefix("folder:") }

    /// The terminal tab and pane a terminal agent's `paneKey` (`<tabId>:<leafId>`) names.
    public struct TerminalPane: Equatable, Sendable {
        public let tabId: String
        public let leafId: String

        public init(tabId: String, leafId: String) {
            self.tabId = tabId
            self.leafId = leafId
        }
    }

    public var terminalPane: TerminalPane? {
        guard let paneKey else { return nil }
        let parts = paneKey.split(separator: ":", maxSplits: 1).map(String.init)
        guard parts.count == 2 else { return nil }
        return TerminalPane(tabId: parts[0], leafId: parts[1])
    }

    /// What showing this agent can do, as far as the CLI allows. `OrcaClient.show(_:)`
    /// follows it, and the menu tells the owner before they click.
    public enum ShowAction: Equatable, Sendable {
        /// Switch Orca to the agent's terminal tab.
        case switchToTerminal
        /// Open the agent's git worktree. The CLI cannot focus a chat tab yet.
        case openWorktree
        /// Only bring Orca forward: the CLI cannot open folder workspaces yet.
        case bringOrcaForward
    }

    public var showAction: ShowAction {
        if kind != .chat, terminalPane != nil { return .switchToTerminal }
        if !isInFolderWorkspace, !worktreeId.isEmpty { return .openWorktree }
        return .bringOrcaForward
    }

    /// How the agent appears in the pet's menu: "repo / workspace · title".
    public var menuLabel: String {
        let place = [repo, workspace].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " / ")
        let name = title.isEmpty ? orcaSessionId : title
        return place.isEmpty ? name : "\(place) · \(name)"
    }
}
