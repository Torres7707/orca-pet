import AppKit
import OrcaPetCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let originKey = "petWindowOrigin"

    private var panel: PetPanel?
    private var model: PetModel?
    private var screensAsleep = false
    private var sessionInactive = false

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
        interaction.onRightClick = { [weak interaction] event in
            guard let interaction else { return }
            SettingsMenu.make().popUp(positioning: nil, at: interaction.convert(event.locationInWindow, from: nil), in: interaction)
        }
        interaction.onDragEnded = { [weak self] in self?.saveOrigin() }

        let panel = PetPanel(content: container)
        panel.setFrameOrigin(initialOrigin())
        panel.orderFrontRegardless()
        model.start()
        self.panel = panel
        self.model = model

        // Stop redrawing while the cat is covered or on another Space.
        NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification, object: panel, queue: .main
        ) { [weak panel, weak model] _ in
            MainActor.assumeIsolated {
                guard let panel, let model else { return }
                model.setVisible(panel.occlusionState.contains(.visible))
            }
        }
        // The panel may already be covered before the first notification.
        model.setVisible(panel.occlusionState.contains(.visible))

        // Poll slowly while the screens sleep or the session is locked. The
        // screens can wake on the lock screen, so wait for both to come back.
        let workspace = NSWorkspace.shared.notificationCenter
        for (name, update) in [
            (NSWorkspace.screensDidSleepNotification, { (d: AppDelegate) in d.screensAsleep = true }),
            (NSWorkspace.screensDidWakeNotification, { (d: AppDelegate) in d.screensAsleep = false }),
            (NSWorkspace.sessionDidResignActiveNotification, { (d: AppDelegate) in d.sessionInactive = true }),
            (NSWorkspace.sessionDidBecomeActiveNotification, { (d: AppDelegate) in d.sessionInactive = false }),
        ] {
            workspace.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let model = self.model else { return }
                    update(self)
                    let asleep = self.screensAsleep || self.sessionInactive
                    Task { await model.setScreenAsleep(asleep) }
                }
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, let panel = self.panel else { return }
                panel.setFrameOrigin(self.placement(saved: panel.frame.origin))
            }
        }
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
        // Uses the latest poll (at most 3 s old) so the menu opens at once.
        let menu = AgentMenu.make(mood: model.mood, waiting: model.waiting) { agent in
            Task { await model.show(agent) }
        }
        menu.popUp(positioning: nil, at: view.convert(event.locationInWindow, from: nil), in: view)
    }
}
