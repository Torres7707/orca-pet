/// One row of the pet's list for a bot's Needs you item: which item it opens
/// and what it says.
public struct BotMenuEntry: Equatable, Sendable {
    public let item: BotItem
    /// "<bot name>：<item title>".
    public let title: String
    /// What choosing the row does, then what the bot asks, at most 50 columns
    /// like an agent row's second line.
    public let detail: String
}

extension BotItem {
    /// The rows for the bots' Needs you items, one per item, in the same order.
    public static func menuEntries(for items: [BotItem]) -> [BotMenuEntry] {
        items.map { item in
            let name = item.title.oneLine(maxWidth: .max) ?? "#\(item.number)"
            let hint = item.chatId == nil ? "→ 只开 Orca / Orca only" : "→ bot 对话 / bot chat"
            let room = detailWidth - hint.displayWidth - AgentMenuEntry.separator.displayWidth
            let detail = [hint, (item.question ?? "").oneLine(maxWidth: room)]
                .compactMap { $0 }
                .joined(separator: AgentMenuEntry.separator)
            return BotMenuEntry(item: item, title: "\(item.botName)：\(name)", detail: detail)
        }
    }

    /// One row naming the bots whose items the last poll could not read, or
    /// nil when every bot was read.
    public static func unreadText(for bots: [String]) -> String? {
        guard !bots.isEmpty else { return nil }
        return "读不到 \(bots.joined(separator: "、")) 的事项 / Couldn't read \(bots.joined(separator: ", "))"
    }

    /// The row shown when `orca bot list` failed: whether the badge still
    /// shows items from an earlier read or has gone.
    public static func listUnreadText(badgeKept: Bool) -> String {
        badgeKept
            ? "读不到 bot 列表，圆标是上次的 / Couldn't read the bot list; badge may be old"
            : "读不到 bot 列表 / Couldn't read the bot list"
    }

    private static let detailWidth = 50
}
