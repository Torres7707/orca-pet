import XCTest
import OrcaPetCore

final class BotMenuEntryTests: XCTestCase {
    private func item(bot: String = "Forge", number: Int = 14, title: String = "Merge the login fix",
                      question: String? = nil, chatId: String? = "chat-1") -> BotItem {
        BotItem(botId: "bot-\(bot)", botName: bot, number: number, title: title,
                question: question, chatId: chatId, lastActivityAt: 0)
    }

    func testTitleIsTheBotNameThenTheItemTitle() {
        let entries = BotItem.menuEntries(for: [item(), item(bot: "Mori", number: 3, title: "清理下载文件夹")])
        XCTAssertEqual(entries.map(\.title), ["Forge：Merge the login fix", "Mori：清理下载文件夹"])
        XCTAssertEqual(entries.map(\.item.number), [14, 3])
    }

    func testAnItemWithNoTitleShowsItsNumber() {
        XCTAssertEqual(BotItem.menuEntries(for: [item(title: "  ")]).map(\.title), ["Forge：#14"])
    }

    func testDetailSaysTheRowOpensTheBotsChatThenWhatTheBotAsks() {
        let entries = BotItem.menuEntries(for: [
            item(question: "Merge now\nor wait?"),
            item(number: 15, question: nil),
        ])
        XCTAssertEqual(entries.map(\.detail), [
            "→ bot 对话 / bot chat · Merge now or wait?",
            "→ bot 对话 / bot chat",
        ])
    }

    func testAnItemWithoutAChatOnlyBringsOrcaForward() {
        XCTAssertEqual(BotItem.menuEntries(for: [item(chatId: nil)]).map(\.detail), ["→ 只开 Orca / Orca only"])
    }

    func testALongQuestionIsCutToFitFiftyColumns() {
        let question = String(repeating: "要不要现在合并这个修复", count: 5)
        let detail = BotItem.menuEntries(for: [item(question: question)])[0].detail
        // 21 columns of hint, 3 of separator, 24 of question (12 wide characters), 1 for "…".
        XCTAssertEqual(detail, "→ bot 对话 / bot chat · 要不要现在合并这个修复要…")
    }

    func testUnreadBotsAreNamedInOneRow() {
        XCTAssertNil(BotItem.unreadText(for: []))
        XCTAssertEqual(BotItem.unreadText(for: ["Mori", "AIHOT"]), "读不到 Mori、AIHOT 的事项 / Couldn't read Mori, AIHOT")
    }

    func testAnUnreadBotListHasItsOwnRow() {
        XCTAssertEqual(BotItem.listUnreadText, "读不到 bot 列表，圆标是上次的 / Couldn't read the bot list; badge may be old")
    }
}
