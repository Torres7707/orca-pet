import XCTest
import OrcaPetCore

final class ShowAgentTests: XCTestCase {
    private let worktree = "00000000-0000-4000-8000-000000000003::/Users/dev/projects/demo-app"

    private func agent(titled title: String) async throws -> WaitingAgent {
        let agents = try await OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])).waitingAgents()
        return try XCTUnwrap(agents.first { $0.title == title })
    }

    func testTerminalAgentSwitchesToItsTerminalTab() async throws {
        let runner = FakeRunner(["terminal list": .fixture("terminal-list")])
        await OrcaClient(runner: runner).show(try await agent(titled: "Claude Code"))

        XCTAssertEqual(runner.received, [
            ["terminal", "list", "--json"],
            ["terminal", "switch", "--terminal", "term_00000000-0000-4000-8000-000000000019", "--json"],
            ["window", "focus", "main", "--json"],
        ])
    }

    func testTerminalAgentWithoutALiveTerminalOpensItsWorktree() async throws {
        let runner = FakeRunner(["terminal list": .text(#"{"ok": true, "result": {"terminals": []}}"#)])
        await OrcaClient(runner: runner).show(try await agent(titled: "Claude Code"))

        XCTAssertEqual(runner.received, [
            ["terminal", "list", "--json"],
            ["worktree", "activate", "--worktree", "id:\(worktree)", "--json"],
            ["window", "focus", "main", "--json"],
        ])
    }

    func testChatAgentInAGitWorktreeOpensTheWorktree() async throws {
        let runner = FakeRunner()
        await OrcaClient(runner: runner).show(try await agent(titled: "Fix login redirect"))

        XCTAssertEqual(runner.received, [
            ["worktree", "activate", "--worktree", "id:\(worktree)", "--json"],
            ["window", "focus", "main", "--json"],
        ])
    }

    func testAgentInAFolderWorkspaceOnlyBringsOrcaForward() async throws {
        let runner = FakeRunner()
        await OrcaClient(runner: runner).show(try await agent(titled: "Weekly summary"))

        XCTAssertEqual(runner.received, [["window", "focus", "main", "--json"]])
    }

    func testAFailedStepDoesNotStopTheRest() async throws {
        let runner = FakeRunner([
            "terminal list": .failure(OrcaError.exitStatus(1)),
            "worktree activate": .fixture("error"),
        ])
        await OrcaClient(runner: runner).show(try await agent(titled: "Claude Code"))

        XCTAssertEqual(runner.received.map { $0.prefix(2).joined(separator: " ") }, [
            "terminal list", "worktree activate", "window focus",
        ])
    }

    func testShowingNeverSendsInputToAnAgent() async throws {
        let runner = FakeRunner(["terminal list": .fixture("terminal-list")])
        let client = OrcaClient(runner: runner)
        for title in ["Claude Code", "Fix login redirect", "Weekly summary"] {
            await client.show(try await agent(titled: title))
        }

        let forbidden = ["agent send", "terminal send", "orchestration send", "orchestration reply"]
        XCTAssertFalse(runner.received.contains { forbidden.contains($0.prefix(2).joined(separator: " ")) })
    }
}
