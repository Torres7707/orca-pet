import AppKit
import OrcaPetCore
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: PetPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let host = NSHostingView(rootView: CatView(mood: .napping))
        host.frame = NSRect(origin: .zero, size: PetPanel.size)
        let panel = PetPanel(content: host)
        panel.setFrameOrigin(PetPanel.defaultOrigin(on: NSScreen.main))
        panel.orderFrontRegardless()
        self.panel = panel
    }
}
