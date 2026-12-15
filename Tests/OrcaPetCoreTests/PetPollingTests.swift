import XCTest
import OrcaPetCore

@MainActor
final class PetPollingTests: XCTestCase {
    private let locked: [String: Any] = ["kCGSSessionOnConsoleKey": true, "CGSSessionScreenIsLocked": true]

    func testPollsEveryThreeSecondsWhileTheScreenIsAwake() {
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: FakeRunner()), scheduler: scheduler)

        model.start()

        XCTAssertEqual(scheduler.liveIntervals, [3])
    }

    func testLaunchedOnTheLockScreenPollsEveryThirtySeconds() {
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: FakeRunner()), scheduler: scheduler)

        model.start(power: PowerState(sessionInfo: locked))

        XCTAssertEqual(scheduler.armed.map(\.interval), [30])
    }

    func testScreenSleepReArmsTheTimerAtThirtySeconds() async {
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: FakeRunner()), scheduler: scheduler)
        model.start()

        await model.handle(.screensDidSleep)

        XCTAssertEqual(scheduler.liveIntervals, [30])
    }

    func testWakingTheScreenReArmsAtThreeSecondsAndPollsAtOnce() async {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start(power: PowerState(sessionInfo: locked))
        await waitForFirstPoll(runner)

        await model.handle(.sessionDidBecomeActive)

        XCTAssertEqual(scheduler.liveIntervals, [3])
        XCTAssertEqual(runner.received.count, 2)
        XCTAssertEqual(model.mood, .alert(3))
    }

    func testScreensWakingOnTheLockScreenKeepPollingSlow() async {
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitForFirstPoll(runner)

        await model.handle(.sessionDidResignActive)
        await model.handle(.screensDidSleep)
        await model.handle(.screensDidWake)

        XCTAssertEqual(scheduler.liveIntervals, [30])
        XCTAssertEqual(runner.received.count, 1, "no poll until the session is back")
    }

    func testEachTickPolls() async {
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitForFirstPoll(runner)

        scheduler.fire()
        await waitUntil { runner.received.count == 2 }

        XCTAssertEqual(runner.received.count, 2)
    }

    /// `start()` polls once in a background task; wait for it so later counts are exact.
    private func waitForFirstPoll(_ runner: FakeRunner) async {
        await waitUntil { runner.received.count >= 1 }
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
