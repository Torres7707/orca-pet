import XCTest
import OrcaPetCore

@MainActor
final class PetPollingTests: XCTestCase {
    func testPollsEveryThreeSecondsWhileTheScreenIsAwake() {
        let model = PetModel(client: OrcaClient(runner: FakeRunner()))
        XCTAssertEqual(model.pollInterval, 3)
    }

    func testPollsAtMostEveryThirtySecondsWhileTheScreenSleeps() async {
        let model = PetModel(client: OrcaClient(runner: FakeRunner()))

        await model.setScreenAsleep(true)

        XCTAssertGreaterThanOrEqual(model.pollInterval, 30)
    }

    func testWakingTheScreenPollsAtOnce() async {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let model = PetModel(client: OrcaClient(runner: runner))
        await model.setScreenAsleep(true)
        XCTAssertEqual(runner.received.count, 0)

        await model.setScreenAsleep(false)

        XCTAssertEqual(runner.received, [["agent", "list", "--json"]])
        XCTAssertEqual(model.mood, .alert(3))
        XCTAssertEqual(model.pollInterval, 3)
    }
}
