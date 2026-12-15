import AppKit
import OrcaPetCore

/// The left-click menu: the waiting agents and the bots' Needs you items,
/// each one a way into Orca, or why the cat is grey.
@MainActor
enum AgentMenu {
    static func make(
        mood: PetMood,
        waiting: [WaitingAgent],
        botItems: [BotItem],
        unreadBots: [String],
        botListUnread: Bool,
        offlineReason: OfflineReason?,
        onChoose: @escaping (WaitingAgent) -> Void,
        onChooseItem: @escaping (BotItem) -> Void
    ) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(disabled(mood.statusText))
        if mood == .offline {
            if let offlineReason { addOfflineReason(offlineReason, to: menu) }
            return menu
        }
        if !waiting.isEmpty {
            menu.addItem(.separator())
            for entry in WaitingAgent.menuEntries(for: waiting) {
                let agent = entry.agent
                let item = ClosureMenuItem(title: entry.title) { onChoose(agent) }
                // What a click does, then why the agent waits.
                item.attributedTitle = twoLineTitle(entry.title, entry.detail)
                item.toolTip = agent.lastAssistantMessage
                menu.addItem(item)
            }
        }
        addBotItems(botItems, unreadBots: unreadBots, listUnread: botListUnread, to: menu, onChoose: onChooseItem)
        return menu
    }

    /// The bots' Needs you items in their own section under a header, each
    /// row marked with a speech bubble so it reads apart from agent rows.
    private static func addBotItems(
        _ items: [BotItem], unreadBots: [String], listUnread: Bool, to menu: NSMenu,
        onChoose: @escaping (BotItem) -> Void
    ) {
        let unread = BotItem.unreadText(for: unreadBots)
        guard !items.isEmpty || unread != nil || listUnread else { return }
        menu.addItem(.separator())
        menu.addItem(disabled("bot 需要你 / Bots need you"))
        let bubble = NSImage(systemSymbolName: "bubble.left.fill", accessibilityDescription: "bot")
        for entry in BotItem.menuEntries(for: items) {
            let botItem = entry.item
            let item = ClosureMenuItem(title: entry.title) { onChoose(botItem) }
            item.attributedTitle = twoLineTitle(entry.title, entry.detail)
            item.image = bubble
            item.toolTip = botItem.question
            menu.addItem(item)
        }
        if let unread { menu.addItem(disabled(unread)) }
        if listUnread { menu.addItem(disabled(BotItem.listUnreadText(badgeKept: !items.isEmpty))) }
    }

    /// What went wrong and what to do, then where the pet looked for `orca`.
    private static func addOfflineReason(_ reason: OfflineReason, to menu: NSMenu) {
        menu.addItem(.separator())
        let row = disabled(reason.title)
        row.attributedTitle = twoLineTitle(reason.title, reason.nextStep)
        menu.addItem(row)
        guard !reason.searchedPaths.isEmpty else { return }
        // Enabled only so the submenu opens; the item itself does nothing.
        let searched = NSMenuItem(title: "查找过的位置 / Searched paths", action: nil, keyEquivalent: "")
        let paths = NSMenu()
        paths.autoenablesItems = false
        for path in reason.searchedPaths { paths.addItem(disabled(path)) }
        searched.submenu = paths
        menu.addItem(searched)
    }

    /// The row's title with the short detail under it in smaller grey text.
    private static func twoLineTitle(_ title: String, _ detail: String) -> NSAttributedString {
        // Dynamic colours, so both lines follow Light, Dark and the highlighted row.
        let text = NSMutableAttributedString(string: title, attributes: [
            .font: NSFont.menuFont(ofSize: 0),
            .foregroundColor: NSColor.labelColor,
        ])
        text.append(NSAttributedString(string: "\n" + detail, attributes: [
            .font: NSFont.menuFont(ofSize: NSFont.smallSystemFontSize),
            .foregroundColor: NSColor.secondaryLabelColor,
        ]))
        return text
    }

    private static func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }
}

/// An NSMenuItem that runs a closure, so menus need no target objects.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(title: String, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(fire), keyEquivalent: "")
        target = self
    }

    @available(*, unavailable)
    required init(coder: NSCoder) { fatalError("not used") }

    @objc private func fire() { handler() }
}
