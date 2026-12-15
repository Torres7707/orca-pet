/// A bot's item that waits on the owner: its status is Needs you in
/// `orca bot item list`.
public struct BotItem: Equatable, Sendable, Identifiable {
    public var id: String { "\(botId)#\(number)" }
    public let botId: String
    public let botName: String
    /// The item's number, unique on this computer.
    public let number: Int
    public let title: String
    /// What the bot asks the owner, or nil when it only set the status.
    public let question: String?
    /// The bot chat the item belongs to, or nil when it has none.
    public let chatId: String?
    /// Last change, in milliseconds since 1970.
    public let lastActivityAt: Double

    public init(
        botId: String, botName: String, number: Int, title: String,
        question: String?, chatId: String?, lastActivityAt: Double
    ) {
        self.botId = botId
        self.botName = botName
        self.number = number
        self.title = title
        self.question = question
        self.chatId = chatId
        self.lastActivityAt = lastActivityAt
    }
}

/// What the bots need from the owner, from one poll.
public struct BotNeeds: Equatable, Sendable {
    /// Items in Needs you that the owner has not snoozed, waiting longest first.
    public let items: [BotItem]
    /// Bots whose items could not be read, by name.
    public let unreadBots: [String]
    /// Whether `orca bot list` itself failed (timed out, crashed, unreadable),
    /// so nothing is known about the bots this time.
    public let listUnread: Bool

    public init(items: [BotItem] = [], unreadBots: [String] = [], listUnread: Bool = false) {
        self.items = items
        self.unreadBots = unreadBots
        self.listUnread = listUnread
    }
}
