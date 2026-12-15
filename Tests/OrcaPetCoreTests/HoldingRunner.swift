import Foundation
import OrcaPetCore

/// Wraps a `FakeRunner` and holds the first call to one subcommand until
/// `release()`, like an Orca command that is slow to answer.
final class HoldingRunner: CommandRunner, @unchecked Sendable {
    private let lock = NSLock()
    private let inner: FakeRunner
    private let held: String
    private var hasHeld = false
    private var isReleased = false
    private var waiter: CheckedContinuation<Void, Never>?

    /// `subcommand` is e.g. "worktree activate".
    init(_ inner: FakeRunner, holding subcommand: String) {
        self.inner = inner
        held = subcommand
    }

    /// Whether the held call has arrived and is waiting.
    var isHolding: Bool {
        lock.withLock { hasHeld && !isReleased }
    }

    func release() {
        let waiter: CheckedContinuation<Void, Never>? = lock.withLock {
            isReleased = true
            defer { self.waiter = nil }
            return self.waiter
        }
        waiter?.resume()
    }

    func run(_ arguments: [String]) async throws -> Data {
        let shouldHold: Bool = lock.withLock {
            guard !hasHeld, arguments.prefix(2).joined(separator: " ") == held else { return false }
            hasHeld = true
            return true
        }
        if shouldHold {
            await withCheckedContinuation { continuation in
                let resumeNow: Bool = lock.withLock {
                    if isReleased { return true }
                    waiter = continuation
                    return false
                }
                if resumeNow { continuation.resume() }
            }
        }
        return try await inner.run(arguments)
    }
}
