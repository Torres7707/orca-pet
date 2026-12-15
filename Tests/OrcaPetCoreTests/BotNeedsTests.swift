import XCTest
import OrcaPetCore

final class BotNeedsTests: XCTestCase {
    /// After the fixture's past snooze (1797290000000) and before its future one (1797400000000).
    private let now = Date(timeIntervalSince1970: 1_797_330_000)

    private let mori = "00000000-0000-4000-8000-0000000b0001"
    private let aihot = "00000000-0000-4000-8000-0000000b0002"
    private let forge = "00000000-0000-4000-8000-0000000b0003"

    private func runner() -> FakeRunner {
        FakeRunner([
            "bot list": .fixture("bot-list"),
            "bot item list --bot \(mori)": .fixture("bot-items-empty"),
            "bot item list --bot \(aihot)": .fixture("bot-items-empty"),
            "bot item list --bot \(forge)": .fixture("bot-items-needs-you"),
        ])
    }

    func testNeedsYouItemsComeWithTheirBotWaitingLongestFirst() async {
        let needs = await OrcaClient(runner: runner()).botNeeds(now: now)

        XCTAssertEqual(needs.items.map(\.title), ["Approve the dependency upgrade", "Merge the login fix"])
        XCTAssertEqual(needs.items.map(\.botName), ["Forge", "Forge"])
        XCTAssertEqual(needs.items.map(\.number), [12, 14])
        XCTAssertEqual(needs.unreadBots, [])
    }

    func testItemsTheOwnerSnoozedDoNotCountUntilTheSnoozeEnds() async {
        let client = OrcaClient(runner: runner())
        let during = await client.botNeeds(now: now)
        let after = await client.botNeeds(now: Date(timeIntervalSince1970: 1_797_400_001))

        XCTAssertFalse(during.items.contains { $0.title == "Pick a release date" })
        XCTAssertTrue(after.items.contains { $0.title == "Pick a release date" })
    }

    func testItAsksForTheBotsThenEachBotsNeedsYouItems() async {
        let runner = runner()
        _ = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertEqual(runner.received.first, ["bot", "list", "--json"])
        // The bots are asked at the same time, so in any order.
        XCTAssertEqual(Set(runner.received.dropFirst()), [
            ["bot", "item", "list", "--bot", mori, "--status", "needs-you", "--json"],
            ["bot", "item", "list", "--bot", aihot, "--status", "needs-you", "--json"],
            ["bot", "item", "list", "--bot", forge, "--status", "needs-you", "--json"],
        ])
        XCTAssertEqual(runner.received.count, 4)
    }

    func testABotThatCannotBeReadIsNamedAndTheOtherBotsStillCount() async {
        let runner = runner()
        runner.set("bot item list --bot \(mori)", .failure(OrcaError.timedOut))
        runner.set("bot item list --bot \(aihot)", .fixture("error"))
        let needs = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertEqual(needs.items.map(\.title), ["Approve the dependency upgrade", "Merge the login fix"])
        XCTAssertEqual(needs.unreadBots, ["Mori", "AIHOT"])
    }

    func testWithoutABotListThereAreNoBotItems() async {
        let runner = runner()
        runner.set("bot list", .fixture("error"))
        let needs = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertEqual(needs, BotNeeds())
        XCTAssertEqual(runner.received, [["bot", "list", "--json"]])
    }
}
