import XCTest
import OrcaPetCore

@MainActor
final class PetModelTests: XCTestCase {
    func testCatNapsBeforeTheFirstPoll() {
        let model = PetModel(client: OrcaClient(runner: FakeRunner()))
        XCTAssertEqual(model.mood, .napping)
        XCTAssertEqual(model.waiting, [])
    }

    func testWaitingAgentsWakeTheCatWithTheirCount() async {
        let model = PetModel(client: OrcaClient(runner: FakeRunner(["agent list": .fixture("agent-list")])))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(agents: 3, botItems: 0))
        XCTAssertEqual(model.waiting.map(\.title), ["Weekly summary", "Fix login redirect", "Claude Code"])
    }

    func testCatGoesBackToSleepWhenNothingWaits() async {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let model = PetModel(client: OrcaClient(runner: runner))
        await model.refresh()
        runner.set("agent list", .text(#"{"ok": true, "result": {"agents": []}}"#))
        await model.refresh()

        XCTAssertEqual(model.mood, .napping)
        XCTAssertEqual(model.waiting, [])
    }

    func testCatGoesOfflineWhenOrcaCannotBeRead() async {
        let runner = FakeRunner(["agent list": .fixture("agent-list")])
        let model = PetModel(client: OrcaClient(runner: runner))
        await model.refresh()
        runner.set("agent list", .failure(OrcaError.cliNotFound(CLISearch(pathDirectories: [], locations: [], home: "/Users/dev"))))
        await model.refresh()

        XCTAssertEqual(model.mood, .offline)
        XCTAssertEqual(model.waiting, [])
    }

    func testRefreshesDoNotOverlap() async {
        let runner = GatedRunner()
        let model = PetModel(client: OrcaClient(runner: runner))
        let first = Task { await model.refresh() }
        await runner.waitUntilCalled()
        await model.refresh() // returns at once: a poll is already running
        runner.open()
        await first.value

        XCTAssertEqual(runner.callCount, 1)
        XCTAssertEqual(model.mood, .napping)
    }
}

/// Holds each `agent list` open until the test calls `open()`.
private final class GatedRunner: CommandRunner, @unchecked Sendable {
    private let lock = NSLock()
    private var calls = 0
    private var gate: CheckedContinuation<Void, Never>?
    private var called: CheckedContinuation<Void, Never>?

    var callCount: Int { lock.withLock { calls } }

    func waitUntilCalled() async {
        await withCheckedContinuation { continuation in
            let alreadyCalled = lock.withLock { () -> Bool in
                if calls > 0 { return true }
                called = continuation
                return false
            }
            if alreadyCalled { continuation.resume() }
        }
    }

    func open() {
        lock.withLock { () -> CheckedContinuation<Void, Never>? in
            defer { gate = nil }
            return gate
        }?.resume()
    }

    func run(_ arguments: [String]) async throws -> Data {
        // Only polls are held; the bot list the poll asks for next answers "no bots".
        guard arguments.prefix(2) == ["agent", "list"] else {
            return Data(#"{"ok": true, "result": {"bots": []}}"#.utf8)
        }
        await withCheckedContinuation { continuation in
            let waiter = lock.withLock { () -> CheckedContinuation<Void, Never>? in
                calls += 1
                gate = continuation
                defer { called = nil }
                return called
            }
            waiter?.resume()
        }
        return Data(#"{"ok": true, "result": {"agents": []}}"#.utf8)
    }
}
