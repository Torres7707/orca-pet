import AppKit
import OrcaPetCore

/// The left-click menu: the waiting agents, each one a way into Orca.
@MainActor
enum AgentMenu {
    static func make(mood: PetMood, waiting: [WaitingAgent], onChoose: @escaping (WaitingAgent) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        switch mood {
        case .offline:
            menu.addItem(disabled("连不上 Orca，请确认 Orca 已打开 / Can't reach Orca. Is it running?"))
            return menu
        case .napping where waiting.isEmpty, .alert where waiting.isEmpty:
            menu.addItem(disabled("现在没有 agent 在等你 / No agents waiting"))
            return menu
        default:
            break
        }
        menu.addItem(disabled("\(waiting.count) 个 agent 在等你 / \(waiting.count) waiting"))
        menu.addItem(.separator())
        for agent in waiting {
            let item = ClosureMenuItem(title: label(for: agent)) { onChoose(agent) }
            item.toolTip = agent.lastAssistantMessage
            menu.addItem(item)
        }
        return menu
    }

    static func label(for agent: WaitingAgent) -> String {
        let place = [agent.repo, agent.workspace].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " / ")
        let title = agent.title.isEmpty ? agent.orcaSessionId : agent.title
        return place.isEmpty ? title : "\(place) · \(title)"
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
