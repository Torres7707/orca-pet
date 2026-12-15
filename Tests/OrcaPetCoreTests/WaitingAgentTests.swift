import XCTest
import OrcaPetCore

final class WaitingAgentTests: XCTestCase {
    private func agent(repo: String? = "demo-app", workspace: String = "login-fix", title: String = "Fix login",
                       paneKey: String? = "tab-1:leaf-2") -> WaitingAgent {
        WaitingAgent(orcaSessionId: "s-1", kind: .terminal, state: .waiting, title: title, workspace: workspace,
                     repo: repo, worktreeId: "r::/p", paneKey: paneKey, lastAssistantMessage: nil, updatedAt: 0)
    }

    func testMenuLabelNamesRepoWorkspaceAndTitle() {
        XCTAssertEqual(agent().menuLabel, "demo-app / login-fix · Fix login")
    }

    func testMenuLabelSkipsMissingParts() {
        XCTAssertEqual(agent(repo: nil).menuLabel, "login-fix · Fix login")
        XCTAssertEqual(agent(repo: nil, workspace: "").menuLabel, "Fix login")
        XCTAssertEqual(agent(title: "").menuLabel, "demo-app / login-fix · s-1")
    }

    func testTerminalPaneSplitsThePaneKey() {
        XCTAssertEqual(agent().terminalPane, WaitingAgent.TerminalPane(tabId: "tab-1", leafId: "leaf-2"))
        XCTAssertNil(agent(paneKey: nil).terminalPane)
        XCTAssertNil(agent(paneKey: "no-colon").terminalPane)
    }
}
