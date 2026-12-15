import CoreGraphics

/// Where the cat's window goes on launch.
public enum PetPlacement {
    public static let margin: CGFloat = 24

    /// The saved origin if it is still on a screen (pulled fully on screen),
    /// otherwise the bottom-right corner of the first screen.
    /// `visibleFrames` are screens' visible frames, main screen first.
    public static func origin(saved: CGPoint?, size: CGSize, visibleFrames: [CGRect]) -> CGPoint {
        guard let main = visibleFrames.first else { return saved ?? .zero }
        if let saved {
            let rect = CGRect(origin: saved, size: size)
            if let screen = visibleFrames.first(where: { $0.intersects(rect) }) {
                return CGPoint(
                    x: min(max(saved.x, screen.minX), screen.maxX - size.width),
                    y: min(max(saved.y, screen.minY), screen.maxY - size.height)
                )
            }
        }
        return CGPoint(x: main.maxX - size.width - margin, y: main.minY + margin)
    }
}
