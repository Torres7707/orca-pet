/// A step of `OrcaClient.show(_:)`, for an agent or a bot item, that did not work, so the owner did not
/// land where the menu said.
public struct ShowFailure: Equatable, Sendable {
    public enum Step: Equatable, Sendable {
        case switchToTerminal
        case openWorktree
        case openBotChat
    }

    public let step: Step
    /// Why, in a few words: Orca's own message when it gave one.
    public let reason: String

    public init(step: Step, reason: String) {
        self.step = step
        self.reason = reason
    }
}

extension ShowFailure {
    /// Two lines for the owner: what didn't happen, then why.
    public var message: String {
        let headline: String
        switch step {
        case .switchToTerminal: headline = "没能切到终端标签 / Couldn't switch to its terminal tab"
        case .openWorktree: headline = "没能打开 worktree / Couldn't open its worktree"
        case .openBotChat: headline = "没能打开 bot 对话 / Couldn't open the bot's chat"
        }
        return headline + "\n" + reason
    }
}
