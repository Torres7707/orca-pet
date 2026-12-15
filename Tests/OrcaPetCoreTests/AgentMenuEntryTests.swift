import XCTest
import OrcaPetCore

final class AgentMenuEntryTests: XCTestCase {
    private func agent(id: String = "a1b2c3d4-0000-4000-8000-000000000001", state: WaitingAgent.State = .waiting,
                       repo: String? = "demo-app", workspace: String = "login-fix", title: String = "Fix login",
                       message: String? = nil) -> WaitingAgent {
        WaitingAgent(orcaSessionId: id, kind: .terminal, state: state, title: title, workspace: workspace,
                     repo: repo, worktreeId: "r::/p", paneKey: "tab-1:leaf-2", lastAssistantMessage: message,
                     updatedAt: 0)
    }

    func testTitleSaysWhetherTheAgentNeedsPermissionOrInput() {
        let entries = WaitingAgent.menuEntries(for: [agent(state: .blocked), agent(state: .waiting, title: "Add tests")])
        XCTAssertEqual(entries.map(\.title), [
            "权限 / Permission · demo-app / login-fix · Fix login",
            "输入 / Input · demo-app / login-fix · Add tests",
        ])
    }

    func testTwinAgentsGetAShortSessionIdSoTheyCanBeToldApart() {
        let first = agent(id: "a1b2c3d4-0000-4000-8000-000000000001")
        let second = agent(id: "e5f6a7b8-0000-4000-8000-000000000002")
        let other = agent(id: "c9d0e1f2-0000-4000-8000-000000000003", title: "Add tests")
        let entries = WaitingAgent.menuEntries(for: [first, other, second])
        XCTAssertEqual(entries.map(\.title), [
            "输入 / Input · demo-app / login-fix · Fix login #a1b2c3",
            "输入 / Input · demo-app / login-fix · Add tests",
            "输入 / Input · demo-app / login-fix · Fix login #e5f6a7",
        ])
        XCTAssertEqual(entries.map(\.agent), [first, other, second])
    }

    func testTwinsWhoseIdsStartAlikeShowTheWholeId() {
        let first = agent(id: "a1b2c3d4-0000-4000-8000-000000000001")
        let second = agent(id: "a1b2c3ff-0000-4000-8000-000000000002")
        XCTAssertEqual(WaitingAgent.menuEntries(for: [first, second]).map(\.title), [
            "输入 / Input · demo-app / login-fix · Fix login #a1b2c3d4-0000-4000-8000-000000000001",
            "输入 / Input · demo-app / login-fix · Fix login #a1b2c3ff-0000-4000-8000-000000000002",
        ])
    }

    func testReasonIsTheLastMessageOnOneLine() {
        let entries = WaitingAgent.menuEntries(for: [
            agent(message: "  Which branch\n\nshould I   rebase onto?  "),
            agent(title: "Add tests", message: nil),
            agent(title: "Tidy", message: " \n "),
        ])
        XCTAssertEqual(entries.map(\.reason), ["Which branch should I rebase onto?", nil, nil])
    }

    func testLongReasonIsCutToFiftyCharactersWithAnEllipsis() {
        let long = "I need permission to run the full integration test suite against the staging database."
        let reason = WaitingAgent.menuEntries(for: [agent(message: long)])[0].reason
        XCTAssertEqual(reason, "I need permission to run the full integration tes…")
        XCTAssertEqual(reason?.count, 50)

        let exactlyFifty = "Should I keep the old login page as a fallback? Ok"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: exactlyFifty)])[0].reason, exactlyFifty)
    }

    func testChineseReasonIsCutByDisplayWidthSoItIsNoWiderThanEnglish() {
        let long = "我需要你批准运行完整的集成测试套件，它会连接预发布数据库并写入一些测试数据，然后再清理掉。"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: long)])[0].reason,
                       "我需要你批准运行完整的集成测试套件，它会连接预发…")

        let fiftyColumns = "请确认是否保留旧的登录页面作为备用方案，还是删掉它"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: fiftyColumns)])[0].reason, fiftyColumns)
    }

    func testEachRowSaysWhatAClickWillDo() {
        let terminal = agent(title: "Terminal")
        let chat = WaitingAgent(orcaSessionId: "c1", kind: .chat, state: .waiting, title: "Chat", workspace: "w",
                                repo: "r", worktreeId: "r::/p", paneKey: "session-c1:leaf", lastAssistantMessage: nil,
                                updatedAt: 0)
        let folder = WaitingAgent(orcaSessionId: "f1", kind: .chat, state: .waiting, title: "Notes", workspace: "w",
                                  repo: nil, worktreeId: "folder:f", paneKey: nil, lastAssistantMessage: nil,
                                  updatedAt: 0)
        let paneless = WaitingAgent(orcaSessionId: "t2", kind: .terminal, state: .waiting, title: "Old", workspace: "w",
                                    repo: "r", worktreeId: "r::/p", paneKey: nil, lastAssistantMessage: nil,
                                    updatedAt: 0)
        XCTAssertEqual(WaitingAgent.menuEntries(for: [terminal, chat, folder, paneless]).map(\.hint), [
            "→ 终端标签 / Terminal tab",
            "→ worktree，再点聊天 / Worktree, then chat",
            "→ 只打开 Orca / Just opens Orca",
            "→ worktree / Worktree",
        ])
    }
}
