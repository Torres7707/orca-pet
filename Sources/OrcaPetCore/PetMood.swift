/// What the cat is doing, derived from the latest status poll.
public enum PetMood: Equatable, Sendable {
    /// Nothing is waiting.
    case napping
    /// The owner is needed: `agents` agents wait, and the bots have
    /// `botItems` Needs you items. At least one of them is above zero.
    case alert(agents: Int, botItems: Int)
    /// Orca or the `orca` CLI could not be reached.
    case offline
}

extension PetMood {
    /// Text on the sign the cat holds up, or nil when it holds no sign.
    public var signText: String? {
        switch self {
        case .napping: return nil
        case .alert(let agents, _): return Self.capped(agents)
        case .offline: return "?"
        }
    }

    /// Text on the small round badge on the sign's corner: the bots' Needs
    /// you items, or nil when there are none.
    public var badgeText: String? {
        guard case .alert(_, let botItems) = self, botItems > 0 else { return nil }
        return Self.capped(botItems)
    }

    private static func capped(_ count: Int) -> String {
        count > 99 ? "99+" : String(count)
    }
}

extension PetMood {
    /// One-line status for menus and tooltips, Chinese first.
    public var statusText: String {
        switch self {
        case .napping: return "现在没有 agent 在等你 / No agents waiting"
        case .alert(let agents, 0): return "\(agents) 个 agent 在等你 / \(agents) waiting"
        case .alert(0, let bots): return "\(bots) 个 bot 事项在等你 / \(bots) from bots"
        case .alert(let agents, let bots):
            return "\(agents) 个 agent、\(bots) 个 bot 事项在等你 / \(agents) waiting, \(bots) from bots"
        case .offline: return "连不上 Orca，会自动重试，不用重启 / Can't reach Orca; retrying, no restart needed"
        }
    }
}
