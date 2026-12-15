import AppKit
import OrcaPetCore

/// The menu bar item shown only while the cat is snoozed, since the hidden
/// cat can't be right-clicked. Its menu shows the time left and Resume.
@MainActor
final class SnoozeStatusItem: NSObject, NSMenuDelegate {
    private let model: PetModel
    private var item: NSStatusItem?
    private let timeLeft = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    init(model: PetModel) {
        self.model = model
    }

    func show() {
        guard item == nil else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "moon.zzz", accessibilityDescription: "橘猫暂停中 / Cat snoozed")
        item.button?.toolTip = "橘猫暂停中 / Cat snoozed"

        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        timeLeft.isEnabled = false
        menu.addItem(timeLeft)
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "恢复 / Resume") { [model] in
            Task { await model.resume() }
        })
        item.menu = menu
        self.item = item
    }

    func hide() {
        guard let item else { return }
        NSStatusBar.system.removeStatusItem(item)
        self.item = nil
    }

    /// Refreshes the time left each time the menu opens.
    func menuNeedsUpdate(_ menu: NSMenu) {
        timeLeft.title = model.snoozeTimeLeftText ?? ""
    }
}
