import AppKit
import OrcaPetCore
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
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

        let panel = PetPanel(content: container)
        panel.setFrameOrigin(PetPanel.defaultOrigin(on: NSScreen.main))
        panel.orderFrontRegardless()
        model.start()
        self.panel = panel
        self.model = model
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
