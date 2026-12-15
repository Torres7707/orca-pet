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
}
