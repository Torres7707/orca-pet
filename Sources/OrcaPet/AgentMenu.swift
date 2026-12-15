import AppKit
import OrcaPetCore

/// The left-click menu: the waiting agents, each one a way into Orca.
@MainActor
enum AgentMenu {
    static func make(mood: PetMood, waiting: [WaitingAgent], onChoose: @escaping (WaitingAgent) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.addItem(disabled(mood.statusText))
        guard mood != .offline, !waiting.isEmpty else { return menu }
        menu.addItem(.separator())
        for agent in waiting {
            let item = ClosureMenuItem(title: agent.menuLabel) { onChoose(agent) }
            item.toolTip = agent.lastAssistantMessage
            menu.addItem(item)
        }
        return menu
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
