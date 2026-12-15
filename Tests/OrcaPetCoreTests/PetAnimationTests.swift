import XCTest
import OrcaPetCore

@MainActor
final class PetAnimationTests: XCTestCase {
    func testNappingCatRedrawsAtMostFourTimesASecond() throws {
        let model = PetModel(client: OrcaClient(runner: FakeRunner()))
        XCTAssertEqual(model.mood, .napping)

        let interval = try XCTUnwrap(model.frameInterval)
        XCTAssertGreaterThanOrEqual(interval, 0.25)
    }

    func testHiddenCatDoesNotRedraw() async {
        let model = PetModel(client: OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])))
        await model.refresh()
        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 0))

        model.setVisible(false)

        XCTAssertNil(model.frameInterval)
    }

    func testCatAnimatesAgainWhenShownAgain() async {
        let model = PetModel(client: OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])))
        await model.refresh()
        model.setVisible(false)

        model.setVisible(true)

        XCTAssertEqual(model.frameInterval, 1.0 / 30.0)
    }
}
