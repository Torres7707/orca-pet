import XCTest
import OrcaPetCore

/// What the owner sees near the cat after choosing an agent.
@MainActor
final class ShowNoticeTests: XCTestCase {
    private func chatAgent() async throws -> WaitingAgent {
        try await agent(titled: "Fix login redirect")
    }

    private func agent(titled title: String) async throws -> WaitingAgent {
        let agents = try await OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])).waitingAgents()
        return try XCTUnwrap(agents.first { $0.title == title })
    }

    func testAFailedJumpShowsWhatWentWrong() async throws {
        let runner = FakeRunner(["worktree activate": .fixture("error")])
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler())
        await model.show(try await chatAgent())

        XCTAssertEqual(model.notice, "没能打开 worktree / Couldn't open its worktree\nOrca is not running.")
    }

    func testTheNoticeGoesAwayAfterAFewSecondsAndPollingCarriesOn() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list"), "worktree activate": .fixture("error")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { self.polls(runner) == 1 }
        await model.show(try await chatAgent())

        XCTAssertEqual(scheduler.liveIntervals, [3, 4])
        scheduler.fire()
        XCTAssertNil(model.notice)
        XCTAssertEqual(scheduler.liveIntervals, [3])

        scheduler.fire()
        await waitUntil { self.polls(runner) == 2 }
        XCTAssertEqual(polls(runner), 2)
    }

    func testChoosingAnotherAgentClearsTheLastNotice() async throws {
        let runner = FakeRunner(["worktree activate": .fixture("error")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        await model.show(try await chatAgent())
        runner.set("worktree activate", .fixture("ok"))
        await model.show(try await chatAgent())

        XCTAssertNil(model.notice)
        XCTAssertEqual(scheduler.liveIntervals, [])
    }

    func testALateResultFromAnEarlierClickDoesNotReplaceTheLaterNotice() async throws {
        let runner = HoldingRunner(FakeRunner([
            "worktree activate": .fixture("error"),
            "terminal list": .failure(OrcaError.timedOut),
        ]), holding: "worktree activate")
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        let chat = try await chatAgent()
        let terminal = try await agent(titled: "Claude Code")

        // The first click waits on a slow Orca while the owner clicks another agent.
        let firstClick = Task { await model.show(chat) }
        await waitUntil { runner.isHolding }
        await model.show(terminal)
        let laterNotice = "没能切到终端标签 / Couldn't switch to its terminal tab\norca 没有响应 / orca timed out"
        XCTAssertEqual(model.notice, laterNotice)

        runner.release()
        await firstClick.value

        XCTAssertEqual(model.notice, laterNotice)
        XCTAssertEqual(scheduler.liveIntervals, [4], "only the later notice has a timer")
    }

    // Snooze and the notice both arm timers through the same PollScheduler.

    func testSnoozingHidesTheNoticeAndKeepsOnlyTheSnoozeTimer() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list"), "worktree activate": .fixture("error")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { self.polls(runner) == 1 }
        await model.show(try await chatAgent())
        XCTAssertEqual(scheduler.liveIntervals, [3, 4])

        model.snooze(for: 30 * 60)

        XCTAssertNil(model.notice)
        XCTAssertEqual(scheduler.liveIntervals, [1800], "the notice timer is gone, the snooze end timer runs")
    }

    func testAJumpThatFailsWhileSnoozedShowsNoNotice() async throws {
        let runner = FakeRunner(["worktree activate": .fixture("error")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.snooze(for: 30 * 60)

        // A click made just before snoozing can finish after it.
        await model.show(try await chatAgent())

        XCTAssertNil(model.notice)
        XCTAssertEqual(scheduler.liveIntervals, [1800])
        XCTAssertTrue(model.isSnoozed)
    }

    func testANoticeAfterTheSnoozeClearsWithoutTouchingThePollTimer() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list"), "worktree activate": .fixture("error")])
        let scheduler = FakePollScheduler()
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: scheduler)
        model.start()
        await waitUntil { self.polls(runner) == 1 }
        model.snooze(for: 30 * 60)
        await model.resume()
        await model.show(try await chatAgent())
        XCTAssertEqual(scheduler.liveIntervals, [3, 4])

        scheduler.fire()

        XCTAssertNil(model.notice)
        XCTAssertFalse(model.isSnoozed)
        XCTAssertEqual(scheduler.liveIntervals, [3])
    }

    private func polls(_ runner: FakeRunner) -> Int {
        runner.received.filter { $0.prefix(2) == ["agent", "list"] }.count
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
