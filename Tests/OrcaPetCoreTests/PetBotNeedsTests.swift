import XCTest
import OrcaPetCore

/// How the bots' Needs you items wake the cat, apart from waiting agents.
@MainActor
final class PetBotNeedsTests: XCTestCase {
    /// Inside the fixture's future snooze, after its past one.
    private let now = Date(timeIntervalSince1970: 1_797_330_000)
    private let noAgents = #"{"ok": true, "result": {"agents": []}}"#
    private let forge = "00000000-0000-4000-8000-0000000b0003"

    /// Mori and AIHOT answer with no items unless told otherwise.
    private func runner(agents: FakeRunner.Reply, forgeItems: FakeRunner.Reply) -> FakeRunner {
        FakeRunner([
            "agent list": agents,
            "bot list": .fixture("bot-list"),
            "bot item list": .fixture("bot-items-empty"),
            "bot item list --bot \(forge)": forgeItems,
        ])
    }

    private func model(_ runner: FakeRunner) -> PetModel {
        PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler(), now: { self.now })
    }

    func testOnlyAgentsWaitingShowsNoBadge() async {
        let model = model(runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-empty")))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 0))
        XCTAssertEqual(model.botItems, [])
    }

    func testOnlyBotItemsWakeTheCatWithZeroOnTheSign() async {
        let model = model(runner(agents: .text(noAgents), forgeItems: .fixture("bot-items-needs-you")))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2))
        XCTAssertEqual(model.mood.signText, "0")
        XCTAssertEqual(model.botItems.map(\.title), ["Approve the dependency upgrade", "Merge the login fix"])
        XCTAssertEqual(model.frameInterval, 1.0 / 30.0)
    }

    func testAgentsAndBotItemsAreCountedApart() async {
        let model = model(runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-needs-you")))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 2))
        XCTAssertEqual(model.waiting.count, 3)
        XCTAssertEqual(model.botItems.count, 2)
    }

    func testABotThatCannotBeReadLeavesTheAgentsAloneAndTheCatInColour() async {
        let model = model(runner(agents: .fixture("agent-list"), forgeItems: .failure(OrcaError.timedOut)))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 0))
        XCTAssertEqual(model.waiting.count, 3)
        XCTAssertNil(model.offlineReason)
        XCTAssertEqual(model.unreadBots, ["Forge"])
    }

    func testNoBotItemsWhileTheCatIsOffline() async {
        let model = model(runner(agents: .failure(OrcaError.timedOut), forgeItems: .fixture("bot-items-needs-you")))
        await model.refresh()

        XCTAssertEqual(model.mood, .offline)
        XCTAssertEqual(model.botItems, [])
    }
}
