import Foundation

/// Runs the `orca` CLI with the given arguments and returns its stdout.
/// The seam between orca-pet and Orca: tests swap in recorded output.
public protocol CommandRunner: Sendable {
    func run(_ arguments: [String]) async throws -> Data
}
