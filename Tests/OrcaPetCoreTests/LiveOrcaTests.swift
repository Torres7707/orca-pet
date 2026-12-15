import XCTest
import OrcaPetCore

/// Talks to the real `orca` CLI. Skipped unless ORCA_PET_LIVE=1, because CI
/// has no Orca. Read-only: it lists agents and terminals, never switches.
final class LiveOrcaTests: XCTestCase {
    func testRealCliListsAgents() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ORCA_PET_LIVE"] == "1", "set ORCA_PET_LIVE=1 to run")
        let runner = try XCTUnwrap(ProcessCommandRunner.locate(), "orca CLI not found")
        let agents = try await OrcaClient(runner: runner).waitingAgents()
        print("live waiting agents:", agents.map { "\($0.kind) \($0.state) \($0.workspace) · \($0.title)" })
    }
}
