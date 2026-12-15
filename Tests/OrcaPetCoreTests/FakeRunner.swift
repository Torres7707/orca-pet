import Foundation
import OrcaPetCore

/// Stands in for the `orca` CLI: answers each command from a fixture and
/// records the argument lists it was given.
final class FakeRunner: CommandRunner, @unchecked Sendable {
    enum Reply {
        case fixture(String)
        case text(String)
        case failure(Error)
    }

    struct Failure: Error {}

    private let lock = NSLock()
    private var replies: [String: Reply]
    private var calls: [[String]] = []

    /// `replies` is keyed by the subcommand, e.g. "agent list" or "terminal switch".
    init(_ replies: [String: Reply] = [:]) {
        self.replies = replies
    }

    var received: [[String]] {
        lock.withLock { calls }
    }

    func set(_ subcommand: String, _ reply: Reply) {
        lock.withLock { replies[subcommand] = reply }
    }

    func run(_ arguments: [String]) async throws -> Data {
        let reply: Reply? = lock.withLock {
            calls.append(arguments)
            return replies[arguments.prefix(2).joined(separator: " ")]
        }
        switch reply {
        case .fixture(let name)?:
            return try Fixture.data(name)
        case .text(let text)?:
            return Data(text.utf8)
        case .failure(let error)?:
            throw error
        case nil:
            return try Fixture.data("ok")
        }
    }
}

enum Fixture {
    static func data(_ name: String) throws -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try Data(contentsOf: url)
    }
}
