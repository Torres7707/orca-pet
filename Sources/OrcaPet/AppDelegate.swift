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
        let host = NSHostingView(rootView: PetRootView(model: model))
        host.frame = NSRect(origin: .zero, size: PetPanel.size)
        let panel = PetPanel(content: host)
        panel.setFrameOrigin(PetPanel.defaultOrigin(on: NSScreen.main))
        panel.orderFrontRegardless()
        model.start()
        self.panel = panel
        self.model = model
    }
}
