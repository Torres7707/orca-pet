import XCTest
import OrcaPetCore

/// What the owner sees near the cat after choosing an agent.
@MainActor
final class ShowNoticeTests: XCTestCase {
    private func chatAgent() async throws -> WaitingAgent {
        let agents = try await OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])).waitingAgents()
        return try XCTUnwrap(agents.first { $0.title == "Fix login redirect" })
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

    private func polls(_ runner: FakeRunner) -> Int {
        runner.received.filter { $0.prefix(2) == ["agent", "list"] }.count
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
