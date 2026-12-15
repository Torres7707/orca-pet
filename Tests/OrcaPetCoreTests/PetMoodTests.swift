import XCTest
import OrcaPetCore

final class PetMoodTests: XCTestCase {
    func testNappingCatHoldsNoSign() {
        XCTAssertNil(PetMood.napping.signText)
    }

    func testAlertSignShowsTheWaitingCount() {
        XCTAssertEqual(PetMood.alert(3).signText, "3")
    }

    func testAlertSignCapsLargeCounts() {
        XCTAssertEqual(PetMood.alert(100).signText, "99+")
        XCTAssertEqual(PetMood.alert(99).signText, "99")
    }

    func testOfflineSignShowsQuestionMark() {
        XCTAssertEqual(PetMood.offline.signText, "?")
    }
}
