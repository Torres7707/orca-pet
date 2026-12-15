import XCTest
import OrcaPetCore

/// How the bots' Needs you items wake the cat, apart from waiting agents.
@MainActor
final class PetBotNeedsTests: XCTestCase {
    /// Inside the fixture's future snooze, after its past one.
    /// Moved forward by tests that need time to pass.
    private var now = Date(timeIntervalSince1970: 1_797_330_000)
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

    // A slow bot must not hold back the agents. The poll runs one `orca` per
    // step, each with a 15 s timeout, so a hung bot would otherwise freeze the sign.

    func testAgentsShowWhileTheBotsAreStillAnswering() async {
        let runner = HoldingRunner(runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-needs-you")),
                                   holding: "bot list")
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler(), now: { self.now })
        let poll = Task { await model.refresh() }
        await waitUntil { runner.isHolding }

        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 0))
        XCTAssertEqual(model.waiting.count, 3)

        runner.release()
        await poll.value
        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 2))
    }

    func testTheNextPollCarriesOnWhileABotIsSlowAndTheBadgeFollowsWhenItAnswers() async {
        let inner = runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-needs-you"))
        let runner = HoldingRunner(inner, holding: "bot list")
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler(), now: { self.now })
        let firstPoll = Task { await model.refresh() }
        await waitUntil { runner.isHolding }

        inner.set("agent list", .text(noAgents))
        await model.refresh()

        XCTAssertEqual(inner.polls, 2, "the second poll ran")
        XCTAssertEqual(model.mood, .napping)
        // The held call reaches `inner` only once released, so any `bot list` here is a second read.
        XCTAssertEqual(inner.received.filter { $0.prefix(2) == ["bot", "list"] }.count, 0,
                       "no second bot read while the first is out")

        runner.release()
        await firstPoll.value
        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2), "the late bot answer joins the newer agent count")
    }

    func testABotAnswerFromBeforeTheCatWentOfflineIsDropped() async {
        let inner = runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-needs-you"))
        let runner = HoldingRunner(inner, holding: "bot list")
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler(), now: { self.now })
        let firstPoll = Task { await model.refresh() }
        await waitUntil { runner.isHolding }

        inner.set("agent list", .failure(OrcaError.timedOut))
        await model.refresh()
        XCTAssertEqual(model.mood, .offline)

        runner.release()
        await firstPoll.value
        XCTAssertEqual(model.mood, .offline)
        XCTAssertEqual(model.botItems, [])
    }

    func testABotListThatTimesOutKeepsTheLastBadgeAndSaysSo() async {
        let inner = runner(agents: .text(noAgents), forgeItems: .fixture("bot-items-needs-you"))
        let model = model(inner)
        await model.refresh()
        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2))

        inner.set("bot list", .failure(OrcaError.timedOut))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2))
        XCTAssertEqual(model.botItems.count, 2)
        XCTAssertTrue(model.botListUnread)

        inner.set("bot list", .fixture("bot-list"))
        await model.refresh()
        XCTAssertFalse(model.botListUnread)
    }

    func testABadgeKeptForAFailingBotListGoesAfterAMinute() async {
        let inner = runner(agents: .text(noAgents), forgeItems: .fixture("bot-items-needs-you"))
        let model = model(inner)
        await model.refresh()
        inner.set("bot list", .failure(OrcaError.timedOut))

        now += 60
        await model.refresh()
        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2), "kept for up to 60 s after the last good read")

        now += 1
        await model.refresh()
        XCTAssertEqual(model.mood, .napping, "the old items no longer keep the cat awake")
        XCTAssertEqual(model.botItems, [])
        XCTAssertTrue(model.botListUnread, "the menu still says the bots could not be read")
    }

    func testABotListThatFailsFromTheStartShowsNoBadge() async {
        let inner = runner(agents: .text(noAgents), forgeItems: .fixture("bot-items-needs-you"))
        inner.set("bot list", .failure(OrcaError.timedOut))
        let model = model(inner)
        await model.refresh()

        XCTAssertEqual(model.mood, .napping)
        XCTAssertTrue(model.botListUnread)
    }

    func testTheUnreadBotListRowSaysWhetherTheBadgeIsOld() {
        XCTAssertEqual(BotItem.listUnreadText(badgeKept: true),
                       "读不到 bot 列表，圆标是上次的 / Couldn't read the bot list; badge may be old")
        XCTAssertEqual(BotItem.listUnreadText(badgeKept: false), "读不到 bot 列表 / Couldn't read the bot list")
    }

    func testABotAnswerFromBeforeTheCatWentOfflineIsDroppedEvenAfterItIsBack() async {
        let inner = runner(agents: .fixture("agent-list"), forgeItems: .fixture("bot-items-needs-you"))
        let runner = HoldingRunner(inner, holding: "bot list")
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler(), now: { self.now })
        let firstPoll = Task { await model.refresh() }
        await waitUntil { runner.isHolding }

        inner.set("agent list", .failure(OrcaError.timedOut))
        await model.refresh()
        XCTAssertEqual(model.mood, .offline)
        // Orca is back before the old bot read answers; this poll skips the bot read.
        inner.set("agent list", .text(noAgents))
        await model.refresh()
        XCTAssertEqual(model.mood, .napping)

        runner.release()
        await firstPoll.value
        XCTAssertEqual(model.botItems, [], "the answer was asked for before the cat went offline")
        XCTAssertEqual(model.mood, .napping)

        // The next poll reads the bots afresh.
        await model.refresh()
        XCTAssertEqual(model.mood, .alert(agents: 0, botItems: 2))
    }

    private func waitUntil(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 5_000_000)
        }
    }
}
