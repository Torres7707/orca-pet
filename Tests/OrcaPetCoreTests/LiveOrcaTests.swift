import XCTest
import OrcaPetCore

/// Talks to the real `orca` CLI. Skipped unless ORCA_PET_LIVE=1, because CI
/// has no Orca. Read-only: it lists agents, terminals and bot items, never switches.
final class LiveOrcaTests: XCTestCase {
    func testRealCliListsAgents() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ORCA_PET_LIVE"] == "1", "set ORCA_PET_LIVE=1 to run")
        let runner = try XCTUnwrap(ProcessCommandRunner.locate(), "orca CLI not found")
        let agents = try await OrcaClient(runner: runner).waitingAgents()
        // Print only counts: titles and workspace names are the owner's data.
        print("live waiting agents:", agents.count, "terminal:", agents.filter { $0.kind == .terminal }.count)
    }

    func testRealCliListsBotNeedsYouItems() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["ORCA_PET_LIVE"] == "1", "set ORCA_PET_LIVE=1 to run")
        let runner = try XCTUnwrap(ProcessCommandRunner.locate(), "orca CLI not found")
        let needs = await OrcaClient(runner: runner).botNeeds(now: Date())
        // Counts only: item titles are the owner's data.
        print("live bot needs-you items:", needs.items.count, "unread bots:", needs.unreadBots.count)
        XCTAssertEqual(needs.unreadBots, [])
    }
}
