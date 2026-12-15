import AppKit
import OrcaPetCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private static let originKey = "petWindowOrigin"

    private var panel: PetPanel?
    private var model: PetModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let runner: CommandRunner = ProcessCommandRunner.locate() ?? MissingCommandRunner()
        let model = PetModel(client: OrcaClient(runner: runner))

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
        // Refresh first so the list matches what Orca shows right now.
        Task { @MainActor in
            await model.refresh()
            let menu = AgentMenu.make(mood: model.mood, waiting: model.waiting) { agent in
                Task { await model.client.show(agent) }
            }
            menu.popUp(positioning: nil, at: view.convert(event.locationInWindow, from: nil), in: view)
        }
    }
}
