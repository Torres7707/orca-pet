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
            agent(message: "  Which branch\n\nshould I   rebase?  "),
            agent(title: "Add tests", message: nil),
            agent(title: "Tidy", message: " \n "),
        ])
        XCTAssertEqual(entries.map(\.reason), ["Which branch should I rebase?", nil, nil])
    }

    // A terminal agent's hint "→ 终端 / Terminal" takes 17 columns and " · " 3,
    // so its reason gets the other 30 of the row's 50.
    func testLongReasonIsCutToFitBesideTheHintWithAnEllipsis() {
        let long = "I need permission to run the full integration test suite against the staging database."
        let reason = WaitingAgent.menuEntries(for: [agent(message: long)])[0].reason
        XCTAssertEqual(reason, "I need permission to run the …")
        XCTAssertEqual(reason?.count, 30)

        let exactlyThirty = "Should I keep the old one? Yes"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: exactlyThirty)])[0].reason, exactlyThirty)
    }

    func testChineseReasonIsCutByDisplayWidthSoItIsNoWiderThanEnglish() {
        let long = "我需要你批准运行完整的集成测试套件，它会连接预发布数据库并写入一些测试数据，然后再清理掉。"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: long)])[0].reason,
                       "我需要你批准运行完整的集成测…")

        let thirtyColumns = "请确认是否保留旧的登录页面作为"
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: thirtyColumns)])[0].reason, thirtyColumns)
    }

    func testHintAndReasonShareOneFiftyColumnLine() {
        let english = "I need permission to run the full integration test suite against the staging database."
        let chinese = "我需要你批准运行完整的集成测试套件，它会连接预发布数据库并写入一些测试数据，然后再清理掉。"
        let rows = [english, chinese].flatMap { message in
            [
                agent(message: message),
                WaitingAgent(orcaSessionId: "c1", kind: .chat, state: .waiting, title: "Chat", workspace: "w",
                             repo: "r", worktreeId: "r::/p", paneKey: "session-c1:leaf",
                             lastAssistantMessage: message, updatedAt: 0),
                WaitingAgent(orcaSessionId: "f1", kind: .chat, state: .waiting, title: "Notes", workspace: "w",
                             repo: nil, worktreeId: "folder:f", paneKey: nil, lastAssistantMessage: message,
                             updatedAt: 0),
            ]
        }
        XCTAssertEqual(WaitingAgent.menuEntries(for: rows).map(\.detail), [
            "→ 终端 / Terminal · I need permission to run the …",
            "→ worktree，再点聊天 / then chat · I need permiss…",
            "→ 只开 Orca / Orca only · I need permission to ru…",
            "→ 终端 / Terminal · 我需要你批准运行完整的集成测…",
            "→ worktree，再点聊天 / then chat · 我需要你批准运…",
            "→ 只开 Orca / Orca only · 我需要你批准运行完整的…",
        ])
    }

    func testARowWithNothingSaidShowsOnlyTheHint() {
        XCTAssertEqual(WaitingAgent.menuEntries(for: [agent(message: nil)])[0].detail, "→ 终端 / Terminal")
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
            "→ 终端 / Terminal",
            "→ worktree，再点聊天 / then chat",
            "→ 只开 Orca / Orca only",
            "→ worktree",
        ])
    }
}
