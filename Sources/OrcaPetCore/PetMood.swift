/// What the cat is doing, derived from the latest status poll.
public enum PetMood: Equatable, Sendable {
    /// Nothing is waiting.
    case napping
    /// This many agents are waiting for the owner.
    case alert(Int)
    /// Orca or the `orca` CLI could not be reached.
    case offline
}

extension PetMood {
    /// Text on the sign the cat holds up, or nil when it holds no sign.
    public var signText: String? {
        switch self {
        case .napping: return nil
        case .alert(let count): return count > 99 ? "99+" : String(count)
        case .offline: return "?"
        }
    }
}
