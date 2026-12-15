/// Why a call to the `orca` CLI failed.
public enum OrcaError: Error, Equatable, Sendable {
    /// The `orca` binary could not be found.
    case cliNotFound
    /// The CLI did not finish in time and was killed.
    case timedOut
    /// The CLI exited with a non-zero status and no usable JSON.
    case exitStatus(Int32)
    /// The CLI answered `ok: false`.
    case cli(code: String, message: String)
    /// The output was not the JSON shape we expected.
    case unreadableOutput
}
