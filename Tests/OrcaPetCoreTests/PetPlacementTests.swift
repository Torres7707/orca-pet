import CoreGraphics
import XCTest
import OrcaPetCore

final class PetPlacementTests: XCTestCase {
    private let size = CGSize(width: 140, height: 150)
    private let laptop = CGRect(x: 0, y: 0, width: 1440, height: 875)
    private let monitor = CGRect(x: 1440, y: 0, width: 2560, height: 1415)

    func testFirstLaunchSitsInTheBottomRightCorner() {
        let origin = PetPlacement.origin(saved: nil, size: size, visibleFrames: [laptop, monitor])
        XCTAssertEqual(origin, CGPoint(x: 1440 - 140 - 24, y: 24))
    }

    func testASavedSpotOnScreenIsKept() {
        let saved = CGPoint(x: 2000, y: 600)
        XCTAssertEqual(PetPlacement.origin(saved: saved, size: size, visibleFrames: [laptop, monitor]), saved)
    }

    func testASpotOnAScreenThatIsGoneFallsBackToTheCorner() {
        let saved = CGPoint(x: 2000, y: 600)
        let origin = PetPlacement.origin(saved: saved, size: size, visibleFrames: [laptop])
        XCTAssertEqual(origin, CGPoint(x: 1276, y: 24))
    }

    func testASpotHangingOffTheEdgeIsPulledBackOnScreen() {
        let saved = CGPoint(x: 1400, y: 800)
        let origin = PetPlacement.origin(saved: saved, size: size, visibleFrames: [laptop])
        XCTAssertEqual(origin, CGPoint(x: 1300, y: 725))
    }

    func testNoScreensUsesTheSavedSpotOrZero() {
        XCTAssertEqual(PetPlacement.origin(saved: nil, size: size, visibleFrames: []), .zero)
    }
}
