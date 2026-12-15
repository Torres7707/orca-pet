/// A step of `OrcaClient.show(_:)` that did not work, so the owner did not
/// land where the menu said.
public struct ShowFailure: Equatable, Sendable {
    public enum Step: Equatable, Sendable {
        case switchToTerminal
        case openWorktree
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
        }
        return headline + "\n" + reason
    }
}
