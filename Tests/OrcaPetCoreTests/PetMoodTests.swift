import XCTest
import OrcaPetCore

final class PetMoodTests: XCTestCase {
    func testNappingCatHoldsNoSign() {
        XCTAssertNil(PetMood.napping.signText)
    }

    func testAlertSignShowsTheWaitingCount() {
        XCTAssertEqual(PetMood.alert(agents: 3, botItems: 0).signText, "3")
    }

    func testAlertSignCapsLargeCounts() {
        XCTAssertEqual(PetMood.alert(agents: 100, botItems: 0).signText, "99+")
        XCTAssertEqual(PetMood.alert(agents: 99, botItems: 0).signText, "99")
    }

    func testSignCountsOnlyAgentsAndTheBadgeOnlyBotItems() {
        XCTAssertEqual(PetMood.alert(agents: 2, botItems: 0).signText, "2")
        XCTAssertNil(PetMood.alert(agents: 2, botItems: 0).badgeText)

        XCTAssertEqual(PetMood.alert(agents: 0, botItems: 1).signText, "0")
        XCTAssertEqual(PetMood.alert(agents: 0, botItems: 1).badgeText, "1")

        XCTAssertEqual(PetMood.alert(agents: 3, botItems: 4).signText, "3")
        XCTAssertEqual(PetMood.alert(agents: 3, botItems: 4).badgeText, "4")
    }

    func testBadgeCapsLargeCounts() {
        XCTAssertEqual(PetMood.alert(agents: 0, botItems: 100).badgeText, "99+")
    }

    func testNappingAndOfflineCatsHaveNoBadge() {
        XCTAssertNil(PetMood.napping.badgeText)
        XCTAssertNil(PetMood.offline.badgeText)
    }

    func testOfflineSignShowsQuestionMark() {
        XCTAssertEqual(PetMood.offline.signText, "?")
    }
}

final class PetMoodStatusTextTests: XCTestCase {
    func testStatusTextIsChineseFirstThenEnglish() {
        XCTAssertEqual(PetMood.napping.statusText, "现在没有 agent 在等你 / No agents waiting")
        XCTAssertEqual(PetMood.alert(agents: 2, botItems: 0).statusText, "2 个 agent 在等你 / 2 waiting")
    }

    func testStatusTextCountsBotItemsApart() {
        XCTAssertEqual(PetMood.alert(agents: 0, botItems: 1).statusText, "1 个 bot 事项在等你 / 1 from bots")
        XCTAssertEqual(
            PetMood.alert(agents: 2, botItems: 3).statusText,
            "2 个 agent、3 个 bot 事项在等你 / 2 waiting, 3 from bots"
        )
    }
}
