/// One row of the pet's waiting list: which agent it opens and what it says.
public struct AgentMenuEntry: Equatable, Sendable {
    public let agent: WaitingAgent
    /// "<state> · repo / workspace · title".
    public let title: String
    /// What the agent is waiting on: its last message on one line, cut to 50 characters;
    /// nil when it said nothing.
    public let reason: String?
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
            return AgentMenuEntry(agent: agent, title: title, reason: agent.menuReason)
        }
    }

    private var menuReason: String? {
        let words = (lastAssistantMessage ?? "").split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return nil }
        let line = words.joined(separator: " ")
        guard line.count > Self.reasonLength else { return line }
        return line.prefix(Self.reasonLength - 1) + "…"
    }

    /// Longest reason shown in the menu, in characters, so long messages don't widen it.
    private static let reasonLength = 50

    private static let shortIdLength = 6

    private func shortSessionId(among twins: [WaitingAgent]) -> String {
        let short = String(orcaSessionId.prefix(Self.shortIdLength))
        let clash = twins.contains { $0.id != id && $0.orcaSessionId.prefix(Self.shortIdLength) == short }
        return clash ? orcaSessionId : short
    }
}
