/// One row of the pet's waiting list: which agent it opens and what it says.
public struct AgentMenuEntry: Equatable, Sendable {
    public let agent: WaitingAgent
    /// "<state> · repo / workspace · title".
    public let title: String
    /// What choosing the row does, in a few words.
    public let hint: String
    /// What the agent is waiting on: its last message on one line, cut so that
    /// `detail` fits in 50 columns (Chinese, Japanese, Korean and other wide
    /// characters count as two); nil when it said nothing.
    public let reason: String?

    /// The row's second line: the hint, then the reason. At most 50 columns.
    public var detail: String {
        [hint, reason].compactMap { $0 }.joined(separator: AgentMenuEntry.separator)
    }

    static let separator = " · "
}

extension WaitingAgent.State {
    /// Short tag for the waiting list, Chinese first.
    public var menuTag: String {
        switch self {
        case .blocked: return "权限 / Permission"
        case .waiting: return "输入 / Input"
        }
    }
}

extension WaitingAgent {
    /// The waiting list's rows, one per agent, in the same order. Agents whose
    /// `menuLabel` is the same get their session ID, as short as still tells them apart.
    public static func menuEntries(for agents: [WaitingAgent]) -> [AgentMenuEntry] {
        let twins = Dictionary(grouping: agents, by: \.menuLabel)
        return agents.map { agent in
            var title = "\(agent.state.menuTag) · \(agent.menuLabel)"
            if let group = twins[agent.menuLabel], group.count > 1 {
                title += " #\(agent.shortSessionId(among: group))"
            }
            let hint = agent.menuHint
            let room = Self.detailWidth - hint.displayWidth - AgentMenuEntry.separator.displayWidth
            let reason = (agent.lastAssistantMessage ?? "").oneLine(maxWidth: room)
            return AgentMenuEntry(agent: agent, title: title, hint: hint, reason: reason)
        }
    }

    private var menuHint: String {
        switch showAction {
        case .switchToTerminal: return "→ 终端 / Terminal"
        case .openWorktree where kind == .chat: return "→ worktree，再点聊天 / then chat"
        case .openWorktree: return "→ worktree"
        case .bringOrcaForward: return "→ 只开 Orca / Orca only"
        }
    }

    /// Widest second line of a row, in columns (a Chinese character takes two),
    /// so long messages don't widen the menu.
    private static let detailWidth = 50

    private static let shortIdLength = 6

    private func shortSessionId(among twins: [WaitingAgent]) -> String {
        let short = String(orcaSessionId.prefix(Self.shortIdLength))
        let clash = twins.contains { $0.id != id && $0.orcaSessionId.prefix(Self.shortIdLength) == short }
        return clash ? orcaSessionId : short
    }
}

extension StringProtocol {
    /// Columns the text takes in a menu: wide characters count as two.
    var displayWidth: Int { reduce(0) { $0 + $1.displayWidth } }

    /// The text on one line, whitespace runs collapsed to one space, cut to
    /// `maxWidth` columns ending in "…"; nil when there is no text.
    func oneLine(maxWidth: Int) -> String? {
        let words = split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return nil }
        let line = words.joined(separator: " ")
        guard line.displayWidth > maxWidth else { return line }
        var cut = "", width = 0
        for character in line {
            width += character.displayWidth
            if width > maxWidth - 1 { break }
            cut.append(character)
        }
        return cut + "…"
    }
}

extension Character {
    /// 2 for East Asian wide and full-width characters and emoji, otherwise 1.
    var displayWidth: Int {
        unicodeScalars.contains(where: \.isWide) ? 2 : 1
    }
}

private extension Unicode.Scalar {
    /// East Asian Wide (W) and Fullwidth (F) blocks from Unicode's EastAsianWidth.txt, plus emoji.
    var isWide: Bool {
        if properties.isEmojiPresentation { return true }
        switch value {
        case 0x1100...0x115F,   // Hangul Jamo initials
             0x2E80...0x303E,   // CJK radicals, punctuation
             0x3041...0x33FF,   // kana, Bopomofo, CJK compatibility
             0x3400...0x4DBF,   // CJK extension A
             0x4E00...0x9FFF,   // CJK unified ideographs
             0xA000...0xA4CF,   // Yi
             0xAC00...0xD7A3,   // Hangul syllables
             0xF900...0xFAFF,   // CJK compatibility ideographs
             0xFE30...0xFE4F,   // CJK compatibility forms
             0xFF00...0xFF60,   // full-width forms
             0xFFE0...0xFFE6,   // full-width signs
             0x20000...0x3FFFD: // CJK extensions B and later
            return true
        default:
            return false
        }
    }
}
