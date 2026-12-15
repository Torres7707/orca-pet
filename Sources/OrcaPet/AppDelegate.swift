import AppKit
import Combine
import OrcaPetCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let originKey = "petWindowOrigin"

    private var panel: PetPanel?
    private var model: PetModel?
    private var notice: NoticePanel?
    private var snoozeItem: SnoozeStatusItem?
    private var snoozeSubscription: AnyCancellable?
    /// Notification observers, removed when the app quits.
    private var observers: [(center: NotificationCenter, token: NSObjectProtocol)] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        let model = PetModel(client: OrcaClient(runner: LocatingCommandRunner()))

        let container = NSView(frame: NSRect(origin: .zero, size: PetPanel.size))
        let host = NSHostingView(rootView: PetRootView(model: model))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        let interaction = PetInteractionView(frame: container.bounds)
        interaction.autoresizingMask = [.width, .height]
        container.addSubview(host)
        container.addSubview(interaction)

        interaction.onLeftClick = { [weak self, weak interaction] event in
            guard let self, let interaction else { return }
            self.showAgentMenu(from: interaction, event: event)
        }
        interaction.onRightClick = { [weak interaction, weak model] event in
            guard let interaction else { return }
            let menu = SettingsMenu.make { duration in model?.snooze(for: duration) }
            menu.popUp(positioning: nil, at: interaction.convert(event.locationInWindow, from: nil), in: interaction)
        }
        interaction.onDragEnded = { [weak self] in self?.saveOrigin() }

        let panel = PetPanel(content: container)
        panel.setFrameOrigin(initialOrigin())
        panel.orderFrontRegardless()
        // A login item often starts on the lock screen, before any session
        // notification, so read the session state now.
        model.start(power: PowerState(sessionInfo: CGSessionCopyCurrentDictionary() as? [String: Any]))
        self.panel = panel
        self.model = model
        // Tells the owner when a jump to an agent didn't fully work.
        notice = NoticePanel(model: model, pet: panel)

        // While snoozed the cat is hidden and a menu bar item offers Resume.
        let snoozeItem = SnoozeStatusItem(model: model)
        self.snoozeItem = snoozeItem
        snoozeSubscription = model.$snoozedUntil
            .dropFirst()
            .map { $0 != nil }
            .removeDuplicates()
            .sink { [weak panel, weak model, weak snoozeItem] snoozed in
                guard let panel, let model else { return }
                if snoozed {
                    panel.orderOut(nil)
                    snoozeItem?.show()
                } else {
                    snoozeItem?.hide()
                    panel.orderFrontRegardless()
                    // Don't wait for an occlusion notification that may not
                    // come; a stale `false` would leave the cat frozen.
                    model.setVisible(panel.occlusionState.contains(.visible))
                }
            }

        // Stop redrawing while the cat is covered or on another Space.
        observe(NotificationCenter.default, NSWindow.didChangeOcclusionStateNotification, object: panel) { [weak panel, weak model] in
            guard let panel, let model else { return }
            model.setVisible(panel.occlusionState.contains(.visible))
        }
        // The panel may already be covered before the first notification.
        model.setVisible(panel.occlusionState.contains(.visible))

        // Poll slowly while the screens sleep or the session is locked.
        let workspace = NSWorkspace.shared.notificationCenter
        for (name, event) in [
            (NSWorkspace.screensDidSleepNotification, PowerEvent.screensDidSleep),
            (NSWorkspace.screensDidWakeNotification, .screensDidWake),
            (NSWorkspace.sessionDidResignActiveNotification, .sessionDidResignActive),
            (NSWorkspace.sessionDidBecomeActiveNotification, .sessionDidBecomeActive),
        ] {
            observe(workspace, name) { [weak model] in
                guard let model else { return }
                Task { await model.handle(event) }
            }
        }

        observe(NotificationCenter.default, NSApplication.didChangeScreenParametersNotification) { [weak self] in
            guard let self, let panel = self.panel else { return }
            panel.setFrameOrigin(self.placement(saved: panel.frame.origin))
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        for observer in observers {
            observer.center.removeObserver(observer.token)
        }
        observers = []
        model?.stop()
    }

    /// Runs `handler` on the main thread for each `name` notification and
    /// keeps the token so `applicationWillTerminate` can remove it.
    private func observe(
        _ center: NotificationCenter,
        _ name: Notification.Name,
        object: AnyObject? = nil,
        _ handler: @escaping @MainActor () -> Void
    ) {
        let token = center.addObserver(forName: name, object: object, queue: .main) { _ in
            MainActor.assumeIsolated { handler() }
        }
        observers.append((center, token))
    }

    private func initialOrigin() -> NSPoint {
        let saved = UserDefaults.standard.string(forKey: Self.originKey).map(NSPointFromString)
        return placement(saved: saved)
    }

    private func placement(saved: NSPoint?) -> NSPoint {
        let screens = NSScreen.screens
        let main = NSScreen.main.map { [$0] } ?? []
        let frames = (main + screens.filter { $0 != NSScreen.main }).map(\.visibleFrame)
        return PetPlacement.origin(saved: saved, size: PetPanel.size, visibleFrames: frames)
    }

    private func saveOrigin() {
        guard let panel else { return }
        let origin = placement(saved: panel.frame.origin)
        panel.setFrameOrigin(origin)
        UserDefaults.standard.set(NSStringFromPoint(origin), forKey: Self.originKey)
    }

    private func showAgentMenu(from view: NSView, event: NSEvent) {
        guard let model else { return }
        // Uses the latest poll (at most a few seconds old) so the menu opens at once.
        let menu = AgentMenu.make(
            mood: model.mood,
            waiting: model.waiting,
            botItems: model.botItems,
            unreadBots: model.unreadBots,
            botListUnread: model.botListUnread,
            offlineReason: model.offlineReason,
            onChoose: { agent in Task { await model.show(agent) } },
            onChooseItem: { item in Task { await model.show(item) } }
        )
        menu.popUp(positioning: nil, at: view.convert(event.locationInWindow, from: nil), in: view)
    }
}
