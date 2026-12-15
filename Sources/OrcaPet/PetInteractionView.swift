import AppKit
import OrcaPetCore

/// Sits on top of the cat and turns mouse input into clicks and drags.
/// A press that moves more than a few points drags the panel; otherwise
/// it counts as a click.
final class PetInteractionView: NSView {
    var onLeftClick: ((NSEvent) -> Void)?
    var onRightClick: ((NSEvent) -> Void)?
    var onDragEnded: (() -> Void)?

    private var pressLocation: NSPoint?
    private var windowOriginAtPress: NSPoint?
    private var isDragging = false
    private let dragThreshold: CGFloat = 4

    override func hitTest(_ point: NSPoint) -> NSView? {
        frame.contains(point) ? self : nil
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        pressLocation = NSEvent.mouseLocation
        windowOriginAtPress = window?.frame.origin
        isDragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = pressLocation, let origin = windowOriginAtPress, let window else { return }
        let now = NSEvent.mouseLocation
        let dx = now.x - start.x
        let dy = now.y - start.y
        if !isDragging && hypot(dx, dy) < dragThreshold { return }
        isDragging = true
        window.setFrameOrigin(NSPoint(x: origin.x + dx, y: origin.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        defer { pressLocation = nil; windowOriginAtPress = nil }
        if isDragging {
            isDragging = false
            onDragEnded?()
        } else {
            onLeftClick?(event)
        }
    }

    override func rightMouseUp(with event: NSEvent) {
        onRightClick?(event)
    }
}
