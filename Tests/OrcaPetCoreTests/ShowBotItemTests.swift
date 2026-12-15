import XCTest
import OrcaPetCore

/// Choosing a bot's Needs you item in the menu.
@MainActor
final class ShowBotItemTests: XCTestCase {
    private let forge = "00000000-0000-4000-8000-0000000b0003"
    private let chat = "00000000-0000-4000-8000-0000000c0001"

    private func item(chatId: String? = "00000000-0000-4000-8000-0000000c0001") -> BotItem {
        BotItem(botId: forge, botName: "Forge", number: 14, title: "Merge the login fix",
                question: nil, chatId: chatId, lastActivityAt: 0)
    }

    func testItOpensTheItemsChatInTheBotsTabsThenBringsOrcaForward() async {
        let runner = FakeRunner()
        let failure = await OrcaClient(runner: runner).show(item())

        XCTAssertNil(failure)
        XCTAssertEqual(runner.received, [
            ["bot", "chats", "open", chat, "--bot", forge, "--focus", "--json"],
            ["window", "focus", "main", "--json"],
        ])
    }

    func testAnItemWithoutAChatOnlyBringsOrcaForward() async {
        let runner = FakeRunner()
        let failure = await OrcaClient(runner: runner).show(item(chatId: nil))

        XCTAssertNil(failure)
        XCTAssertEqual(runner.received, [["window", "focus", "main", "--json"]])
    }

    func testItNeverAnswersOrChangesTheItem() async {
        let runner = FakeRunner()
        await OrcaClient(runner: runner).show(item())

        XCTAssertFalse(runner.received.contains { $0.starts(with: ["bot", "item"]) || $0.starts(with: ["bot", "reply"]) })
    }

    func testAChatThatWontOpenSaysWhyAndOrcaStillComesForward() async {
        let runner = FakeRunner(["bot chats": .fixture("bot-chat-not-found")])
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler())
        await model.show(item())

        // Orca's 102-column message, cut to the notice's 100 columns.
        XCTAssertEqual(model.notice, """
        没能打开 bot 对话 / Couldn't open the bot's chat
        Forge has no chat \(chat). `orca bot chats --bot Forge --all` lists th…
        """)
        XCTAssertEqual(runner.received.last, ["window", "focus", "main", "--json"])
    }

    func testChoosingAnItemClearsTheNoticeFromAnEarlierAgentClick() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list"), "worktree activate": .fixture("error")])
        let model = PetModel(client: OrcaClient(runner: runner), scheduler: FakePollScheduler())
        let agents = try await OrcaClient(runner: runner).waitingAgents()
        await model.show(try XCTUnwrap(agents.first { $0.title == "Fix login redirect" }))
        XCTAssertNotNil(model.notice)

        await model.show(item())

        XCTAssertNil(model.notice)
    }
}
