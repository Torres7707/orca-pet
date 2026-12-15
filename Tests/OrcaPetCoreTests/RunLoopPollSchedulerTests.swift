import XCTest
import OrcaPetCore

@MainActor
final class RunLoopPollSchedulerTests: XCTestCase {
    func testTicksRepeatedlyUntilCancelled() async throws {
        var ticks = 0
        let timer = RunLoopPollScheduler().every(0.05) { ticks += 1 }
        try await Task.sleep(nanoseconds: 400_000_000)
        timer.cancel()
        let ticksWhenCancelled = ticks
        try await Task.sleep(nanoseconds: 200_000_000)

        XCTAssertGreaterThanOrEqual(ticksWhenCancelled, 2)
        XCTAssertEqual(ticks, ticksWhenCancelled, "no ticks after cancel")
    }
}
