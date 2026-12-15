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

    func testABotListThatTimesOutIsReportedNotTakenAsNoBots() async {
        let runner = runner()
        runner.set("bot list", .failure(OrcaError.timedOut))
        let needs = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertTrue(needs.listUnread)
        XCTAssertEqual(needs.items, [])
    }

    func testAnOrcaThatAnswersNoToBotListHasNoBotsAndNothingUnread() async {
        // What an Orca without bots says: `ok: false`, "Unknown command: bot list".
        let runner = runner()
        runner.set("bot list", .text(#"{"ok": false, "error": {"code": "invalid_argument", "message": "Unknown command: bot list"}}"#))
        let needs = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertFalse(needs.listUnread)
        XCTAssertEqual(needs, BotNeeds())
    }

    func testAtMostFourBotsAreAskedAtOnce() async {
        let bots = (1...7).map { #"{"id": "bot-\#($0)", "name": "Bot \#($0)"}"# }.joined(separator: ", ")
        let runner = CountingRunner(botList: #"{"ok": true, "result": {"bots": [\#(bots)]}}"#)
        let needs = await OrcaClient(runner: runner).botNeeds(now: now)

        XCTAssertEqual(needs.unreadBots, [])
        XCTAssertEqual(runner.itemCalls, 7)
        XCTAssertLessThanOrEqual(runner.mostAtOnce, 4)
        XCTAssertGreaterThan(runner.mostAtOnce, 1, "the bots are still asked side by side")
    }
}

/// Answers every bot with no items after a short wait, and records how many
/// bots it was asked about at the same time.
private final class CountingRunner: CommandRunner, @unchecked Sendable {
    private let lock = NSLock()
    private let botList: String
    private var running = 0
    private var most = 0
    private var calls = 0

    init(botList: String) {
        self.botList = botList
    }

    var mostAtOnce: Int { lock.withLock { most } }
    var itemCalls: Int { lock.withLock { calls } }

    func run(_ arguments: [String]) async throws -> Data {
        guard arguments.prefix(3) == ["bot", "item", "list"] else { return Data(botList.utf8) }
        lock.withLock {
            calls += 1
            running += 1
            most = max(most, running)
        }
        try await Task.sleep(nanoseconds: 50_000_000)
        lock.withLock { running -= 1 }
        return Data(#"{"ok": true, "result": {"items": []}}"#.utf8)
    }
}
