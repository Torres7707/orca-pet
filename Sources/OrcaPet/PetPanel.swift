import AppKit
import SwiftUI

/// Borderless, transparent, always-on-top panel that never takes keyboard focus.
final class PetPanel: NSPanel {
    static let size = NSSize(width: 140, height: 150)

    init(content: NSView) {
        super.init(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = content
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Bottom-right corner of the main screen's visible area.
    static func defaultOrigin(on screen: NSScreen?) -> NSPoint {
        let frame = (screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let margin: CGFloat = 24
        return NSPoint(x: frame.maxX - size.width - margin, y: frame.minY + margin)
    }
}
