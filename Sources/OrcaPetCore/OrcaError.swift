/// Why a call to the `orca` CLI failed.
public enum OrcaError: Error, Equatable, Sendable {
    /// The `orca` binary could not be found anywhere the pet looked.
    case cliNotFound(CLISearch)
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

/// Where the pet looked for `orca`: `orca` in each `PATH` directory, then
/// each of `locations`.
public struct CLISearch: Equatable, Sendable {
    public let pathDirectories: [String]
    public let locations: [String]
    /// The owner's home directory, so it can be shown as "~".
    public let home: String

    public init(pathDirectories: [String], locations: [String], home: String) {
        self.pathDirectories = pathDirectories
        self.locations = locations
        self.home = home
    }

    /// Every path tried, in order, each once.
    var candidates: [String] {
        var seen = Set<String>()
        return (pathDirectories.map { "\($0)/orca" } + locations).filter { seen.insert($0).inserted }
    }
}
