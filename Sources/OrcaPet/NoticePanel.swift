import AppKit
import Combine
import OrcaPetCore
import SwiftUI

/// A small speech bubble above the cat that shows `PetModel.notice`. It never
/// takes focus or clicks, and hides when the notice clears.
@MainActor
final class NoticePanel {
    private static let width: CGFloat = 320
    private static let gap: CGFloat = 4

    private let panel: BubblePanel
    private let host: NSHostingView<NoticeBubble>
    private weak var pet: NSWindow?
    private var subscriptions: Set<AnyCancellable> = []

    init(model: PetModel, pet: NSWindow) {
        self.pet = pet
        host = NSHostingView(rootView: NoticeBubble(text: "", width: Self.width))
        // Size the panel by hand; by default the hosting view resizes its window on its own.
        host.sizingOptions = []
        panel = BubblePanel(
            contentRect: NSRect(x: 0, y: 0, width: Self.width, height: 40),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.ignoresMouseEvents = true
        panel.contentView = host
        model.$notice.sink { [weak self] notice in self?.show(notice) }.store(in: &subscriptions)
        // Dragging the cat moves its window on every mouse move; the bubble follows.
        NotificationCenter.default.publisher(for: NSWindow.didMoveNotification, object: pet)
            .sink { [weak self] _ in self?.follow() }
            .store(in: &subscriptions)
    }

    private func show(_ notice: String?) {
        guard let notice, let pet else {
            panel.orderOut(nil)
            return
        }
        let bubble = NoticeBubble(text: notice, width: Self.width)
        host.rootView = bubble
        let height = NSHostingController(rootView: bubble)
            .sizeThatFits(in: NSSize(width: Self.width, height: .greatestFiniteMagnitude)).height
        panel.setContentSize(NSSize(width: Self.width, height: height))
        panel.setFrameOrigin(origin(for: panel.frame.size, beside: pet.frame))
        panel.orderFrontRegardless()
    }

    private func follow() {
        guard panel.isVisible, let pet else { return }
        panel.setFrameOrigin(origin(for: panel.frame.size, beside: pet.frame))
    }

    /// Centred above the cat, or below it when the cat sits at the top, kept on its screen.
    private func origin(for size: NSSize, beside cat: NSRect) -> NSPoint {
        let screen = pet?.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? cat
        var x = cat.midX - size.width / 2
        x = min(max(x, screen.minX), screen.maxX - size.width)
        var y = cat.maxY + Self.gap
        if y + size.height > screen.maxY { y = cat.minY - Self.gap - size.height }
        return NSPoint(x: x, y: y)
    }
}

/// Like `PetPanel`, never the key or main window, whatever its style.
private final class BubblePanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private struct NoticeBubble: View {
    let text: String
    let width: CGFloat

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
            .padding(2)
            .frame(width: width)
            .fixedSize(horizontal: false, vertical: true)
    }
}
