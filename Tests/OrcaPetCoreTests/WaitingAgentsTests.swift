import XCTest
import OrcaPetCore

final class WaitingAgentsTests: XCTestCase {
    func testBlockedAndWaitingAgentsAreListedOldestFirst() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let agents = try await OrcaClient(runner: runner).waitingAgents()

        XCTAssertEqual(agents.map(\.title), ["Weekly summary", "Fix login redirect", "Claude Code"])
        XCTAssertEqual(agents.map(\.state), [.blocked, .blocked, .waiting])
    }

    func testWaitingAgentCarriesWhereItLives() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let agents = try await OrcaClient(runner: runner).waitingAgents()
        let terminal = try XCTUnwrap(agents.first { $0.kind == .terminal })

        XCTAssertEqual(terminal.workspace, "login-fix")
        XCTAssertEqual(terminal.repo, "demo-app")
        XCTAssertEqual(terminal.worktreeId, "00000000-0000-4000-8000-000000000003::/Users/dev/projects/demo-app")
        XCTAssertEqual(terminal.paneKey, "00000000-0000-4000-8000-000000000006:00000000-0000-4000-8000-000000000007")
        XCTAssertEqual(terminal.lastAssistantMessage, "Which branch should I rebase onto?")
    }

    func testItAsksTheCliForJson() async throws {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        _ = try await OrcaClient(runner: runner).waitingAgents()

        XCTAssertEqual(runner.received, [["agent", "list", "--json"]])
    }

    func testUnknownStatesAndExtraFieldsAreIgnored() async throws {
        let json = """
        {"ok": true, "result": {"agents": [
          {"orcaSessionId": "a", "kind": "chat", "state": "sleeping", "worktreeId": "folder:x",
           "workspace": "W", "title": "T", "updatedAt": 1, "brandNewField": [1, 2]},
          {"orcaSessionId": "b", "kind": "hologram", "state": "waiting", "worktreeId": "folder:x",
           "workspace": "W", "title": "U", "updatedAt": 2}
        ]}}
        """
        let runner = FakeRunner(["agent list": .text(json)])
        let agents = try await OrcaClient(runner: runner).waitingAgents()

        XCTAssertEqual(agents.map(\.title), ["U"])
        XCTAssertEqual(agents.first?.kind, .other("hologram"))
    }

    func testNoAgentsMeansEmptyList() async throws {
        let runner = FakeRunner(["agent list": .text(#"{"ok": true, "result": {"agents": []}}"#)])
        let agents = try await OrcaClient(runner: runner).waitingAgents()

        XCTAssertEqual(agents, [])
    }

    func testAnErrorEnvelopeIsAnError() async {
        let runner = FakeRunner(["agent list": .fixture("error")])
        do {
            _ = try await OrcaClient(runner: runner).waitingAgents()
            XCTFail("expected an error")
        } catch let error as OrcaError {
            XCTAssertEqual(error, .cli(code: "runtime_unavailable", message: "Orca is not running."))
        } catch {
            XCTFail("unexpected error \(error)")
        }
    }

    func testGarbageOutputIsAnError() async {
        let runner = FakeRunner(["agent list": .text("orca: command not found")])
        do {
            _ = try await OrcaClient(runner: runner).waitingAgents()
            XCTFail("expected an error")
        } catch {
            XCTAssertTrue(error is OrcaError)
        }
    }
}
