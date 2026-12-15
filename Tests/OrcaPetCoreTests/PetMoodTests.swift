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

final class PetMoodStatusTextTests: XCTestCase {
    func testStatusTextIsChineseFirstThenEnglish() {
        XCTAssertEqual(PetMood.napping.statusText, "现在没有 agent 在等你 / No agents waiting")
        XCTAssertEqual(PetMood.alert(2).statusText, "2 个 agent 在等你 / 2 waiting")
        XCTAssertEqual(PetMood.offline.statusText, "连不上 Orca，请确认 Orca 已打开 / Can't reach Orca. Is it running?")
    }
}
