import XCTest
import OrcaPetCore

@MainActor
final class PetSnoozeTests: XCTestCase {
    func testSnoozedCatDoesNotAnimate() async {
        let model = PetModel(client: OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])))
        await model.refresh()

        model.snooze(for: 30 * 60)

        XCTAssertTrue(model.isSnoozed)
        XCTAssertNil(model.frameInterval)
    }

    func testSnoozeStopsPolling() async {
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { runner.received.count >= 1 }

        model.snooze(for: 30 * 60)
        await model.handle(.screensDidSleep)
        await model.handle(.screensDidWake)
        await settle()

        XCTAssertFalse(scheduler.liveIntervals.contains(3), "the 3 s poll timer is cancelled")
        XCTAssertFalse(scheduler.liveIntervals.contains(30), "a power event does not re-arm it")
        XCTAssertEqual(runner.received.count, 1, "no poll while snoozed")
    }

    func testResumeShowsTheCatAndPollsAtOnce() async {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { runner.received.count >= 1 }
        model.snooze(for: 30 * 60)

        await model.resume()

        XCTAssertFalse(model.isSnoozed)
        XCTAssertEqual(scheduler.liveIntervals, [3])
        XCTAssertEqual(runner.received.count, 2)
        XCTAssertEqual(model.frameInterval, 1.0 / 30.0)
    }

    func testSnoozeEndsByItselfAfterItsDuration() async {
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { runner.received.count >= 1 }

        model.snooze(for: 60 * 60)
        XCTAssertEqual(scheduler.liveIntervals, [3600], "only the end-of-snooze timer runs")
        scheduler.fire()
        await waitUntil { runner.received.count >= 2 }

        XCTAssertFalse(model.isSnoozed)
        XCTAssertEqual(scheduler.liveIntervals, [3], "fires once, then polling is back")
        XCTAssertEqual(runner.received.count, 2)
    }

    func testTimeLeftCountsWholeMinutesRoundedUp() {
        let clock = FakeClock()
        let model = PetModel(client: OrcaClient(runner: FakeRunner()), scheduler: FakePollScheduler(), now: clock.now)
        XCTAssertNil(model.snoozeTimeLeftText, "not snoozed")

        model.snooze(for: 30 * 60)
        XCTAssertEqual(model.snoozeTimeLeftText, "还剩 30 分钟 / 30 min left")

        clock.advance(10 * 60 + 30)
        XCTAssertEqual(model.snoozeTimeLeftText, "还剩 20 分钟 / 20 min left")

        clock.advance(19 * 60 + 1)
        XCTAssertEqual(model.snoozeTimeLeftText, "还剩 1 分钟 / 1 min left")
    }

    func testWakingAfterTheSnoozeEndedResumesAtOnce() async {
        let clock = FakeClock()
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler, now: clock.now)
        model.start()
        await waitUntil { runner.received.count >= 1 }
        model.snooze(for: 30 * 60)
        await model.handle(.screensDidSleep)

        clock.advance(31 * 60)
        await model.handle(.screensDidWake)

        XCTAssertFalse(model.isSnoozed)
        XCTAssertEqual(scheduler.liveIntervals, [3])
        XCTAssertEqual(runner.received.count, 2)
    }

    func testWakingDuringTheSnoozeKeepsItSnoozed() async {
        let clock = FakeClock()
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler, now: clock.now)
        model.snooze(for: 30 * 60)
        await model.handle(.screensDidSleep)

        clock.advance(10 * 60)
        await model.handle(.screensDidWake)

        XCTAssertTrue(model.isSnoozed)
        XCTAssertEqual(scheduler.liveIntervals, [1800])
        XCTAssertEqual(runner.received.count, 0)
    }

    func testStoppingWhileSnoozedKeepsTheEndTimerSoTheCatComesBack() async {
        let runner = FakeRunner()
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { runner.received.count >= 1 }
        model.snooze(for: 30 * 60)

        model.stop()
        XCTAssertEqual(scheduler.liveIntervals, [1800], "the end-of-snooze timer still runs")
        scheduler.fire()
        await waitUntil { !model.isSnoozed }

        XCTAssertFalse(model.isSnoozed)
    }

    func testSnoozingAgainReplacesTheEarlierEndTimer() {
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: FakeRunner()), scheduler: scheduler)

        model.snooze(for: 30 * 60)
        model.snooze(for: 60 * 60)

        XCTAssertEqual(scheduler.liveIntervals, [3600])
    }

    /// Lets tasks started by timer ticks run.
    private func settle() async {
        for _ in 0..<10 { await Task.yield() }
        try? await Task.sleep(nanoseconds: 20_000_000)
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}

/// A clock the test moves by hand.
@MainActor
final class FakeClock {
    private var current = Date(timeIntervalSinceReferenceDate: 0)
    lazy var now: @MainActor () -> Date = { [unowned self] in self.current }
    func advance(_ seconds: TimeInterval) { current += seconds }
}
