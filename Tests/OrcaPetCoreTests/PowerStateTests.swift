import XCTest
import OrcaPetCore

/// `PowerState(sessionInfo:)` reads `CGSessionCopyCurrentDictionary()`.
/// The dictionaries here keep only the keys it reads, with made-up values.
final class PowerStateTests: XCTestCase {
    func testUnlockedSessionOnConsoleIsActive() {
        let state = PowerState(sessionInfo: ["kCGSSessionOnConsoleKey": true])
        XCTAssertFalse(state.isIdle)
    }

    func testLockedSessionIsIdle() {
        let state = PowerState(sessionInfo: ["kCGSSessionOnConsoleKey": true, "CGSSessionScreenIsLocked": true])
        XCTAssertTrue(state.isIdle)
    }

    func testLockFlagGivenAsNumberIsRead() {
        let state = PowerState(sessionInfo: ["kCGSSessionOnConsoleKey": 1, "CGSSessionScreenIsLocked": 1])
        XCTAssertTrue(state.isIdle)
    }

    func testSessionSwitchedAwayFromConsoleIsIdle() {
        let state = PowerState(sessionInfo: ["kCGSSessionOnConsoleKey": false])
        XCTAssertTrue(state.isIdle)
    }

    func testMissingSessionInfoCountsAsActive() {
        XCTAssertFalse(PowerState(sessionInfo: nil).isIdle)
    }
}
