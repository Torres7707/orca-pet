/// Why a call to the `orca` CLI failed.
public enum OrcaError: Error, Equatable, Sendable {
    /// The `orca` binary could not be found at any of `searched`, in search order.
    case cliNotFound(searched: [String])
    /// An `orca` was found at `path` but could not be started: not a
    /// program, a broken script, the wrong architecture, or gone since.
    case cliUnlaunchable(path: String)
    /// The CLI did not finish in time and was killed.
    case timedOut
    /// The CLI exited with a non-zero status and no usable JSON.
    case exitStatus(Int32)
    /// The CLI answered `ok: false`.
    case cli(code: String, message: String)
    /// The output was not the JSON shape we expected.
    case unreadableOutput
}
