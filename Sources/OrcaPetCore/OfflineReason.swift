/// Why the cat is grey, for its menu: what went wrong and what to do.
public struct OfflineReason: Equatable, Sendable {
    /// What went wrong, in a few words.
    public let title: String
    /// One thing the owner can do about it, at most 50 columns.
    public let nextStep: String
    /// Where the pet looked for `orca`, when it found none, as menu rows: how
    /// many `PATH` directories, then the fixed locations with the home
    /// directory as "~", at most `searchedRows` rows. No `PATH` entry or home
    /// directory is shown, since the menu can end up in a screenshot.
    public let searchedPaths: [String]

    public init(title: String, nextStep: String, searchedPaths: [String] = []) {
        self.title = title
        self.nextStep = nextStep
        self.searchedPaths = searchedPaths
    }
}

extension OfflineReason {
    /// Widest next step, in columns, like a waiting agent's second line.
    static let nextStepWidth = 50

    /// The reason for a failed poll.
    init(_ error: Error) {
        switch error {
        case OrcaError.cliNotFound(let search):
            self.init(
                title: "找不到 orca 命令 / orca CLI not found",
                nextStep: "安装 Orca 到应用程序 / Put Orca in Applications",
                searchedPaths: Self.rows(for: search)
            )
        case OrcaError.cliUnlaunchable:
            self.init(title: "orca 无法启动 / orca could not start", nextStep: "重新安装 Orca / Reinstall Orca")
        case OrcaError.cli("runtime_unavailable", _):
            self.init(title: "Orca 没在运行 / Orca is not running", nextStep: "请打开 Orca / Open Orca")
        case OrcaError.cli(let code, let message):
            // `message` is already Orca's readable text (see OrcaClient's envelope).
            self.init(
                title: "Orca 报错 / Orca returned an error",
                nextStep: message.oneLine(maxWidth: Self.nextStepWidth) ?? code.oneLine(maxWidth: Self.nextStepWidth)
                    ?? "请打开 Orca 再试 / Open Orca and try again"
            )
        case OrcaError.timedOut:
            self.init(title: "orca 没有响应 / orca timed out", nextStep: "试试重开 Orca / Try reopening Orca")
        case OrcaError.exitStatus(let status):
            self.init(title: "orca 退出码 \(status) / orca exited with \(status)", nextStep: "请先打开 Orca / Open Orca first")
        case OrcaError.unreadableOutput:
            self.init(title: "看不懂 orca 的输出 / Unreadable orca output", nextStep: "更新 Orca 或橘猫 / Update Orca or the pet")
        default:
            self.init(
                title: "连不上 Orca / Can't reach Orca",
                nextStep: "\(error)".oneLine(maxWidth: Self.nextStepWidth) ?? "请打开 Orca / Open Orca"
            )
        }
    }
}

extension OfflineReason {
    static let searchedRows = 8

    static func rows(for search: CLISearch) -> [String] {
        var seen = Set<String>()
        let locations = search.locations.filter { seen.insert($0).inserted }
        let pathCount = Set(search.pathDirectories.filter { !$0.isEmpty && !seen.contains("\($0)/orca") }).count
        var rows: [String] = []
        if pathCount > 0 {
            rows.append("PATH 里的 \(pathCount) 个目录 / \(pathCount) \(pathCount == 1 ? "dir" : "dirs") on PATH")
        }
        let shown = locations.map { abbreviating(search.home, in: $0) }
        if rows.count + shown.count <= searchedRows {
            return rows + shown
        }
        let room = searchedRows - rows.count - 1
        return rows + shown.prefix(room) + ["…还有 \(shown.count - room) 个位置 / \(shown.count - room) more"]
    }

    /// `path` with a leading `home` written as "~".
    private static func abbreviating(_ home: String, in path: String) -> String {
        var home = home
        while home.count > 1, home.hasSuffix("/") { home.removeLast() }
        guard home.count > 1 else { return path }
        if path == home { return "~" }
        if path.hasPrefix(home + "/") { return "~" + path.dropFirst(home.count) }
        return path
    }
}
