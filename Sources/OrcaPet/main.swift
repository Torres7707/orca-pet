import AppKit
import OrcaPetCore
import SwiftUI

let arguments = CommandLine.arguments
if let index = arguments.firstIndex(of: "--snapshot"), index + 1 < arguments.count {
    // Developer aid: render each mood to a PNG (used for the README screenshot).
    exit(MainActor.assumeIsolated { Snapshot.render(to: arguments[index + 1]) } ? 0 : 1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
