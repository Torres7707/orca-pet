import Foundation

/// Runs the real `orca` binary as a subprocess.
public struct ProcessCommandRunner: CommandRunner {
    public let executable: URL
    public let timeout: TimeInterval

    public init(executable: URL, timeout: TimeInterval = 15) {
        self.executable = executable
        self.timeout = timeout
    }

    /// Where `orca` lives besides `PATH`. Apps started from Finder get a
    /// minimal `PATH`, so the app-bundle paths matter.
    public static func standardLocations(home: String) -> [String] {
        [
            "/Applications/Orca.app/Contents/Resources/bin/orca",
            "\(home)/Applications/Orca.app/Contents/Resources/bin/orca",
            "/opt/homebrew/bin/orca",
            "/usr/local/bin/orca",
        ]
    }

    /// Finds `orca` on `PATH` first, then in `extraLocations`.
    public static func locate(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        extraLocations: [String]? = nil
    ) -> ProcessCommandRunner? {
        let path = candidates(environment: environment, extraLocations: extraLocations)
            .first(where: isProgram)
        return path.map { ProcessCommandRunner(executable: URL(fileURLWithPath: $0)) }
    }

    /// An executable file; `isExecutableFile` alone also accepts directories.
    private static func isProgram(_ path: String) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
            && !isDirectory.boolValue
            && FileManager.default.isExecutableFile(atPath: path)
    }

    /// Where `locate` looks for `orca`, in order, each path once.
    static func candidates(environment: [String: String], extraLocations: [String]?) -> [String] {
        let pathDirectories = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let home = environment["HOME"] ?? NSHomeDirectory()
        var seen = Set<String>()
        return (pathDirectories.map { "\($0)/orca" } + (extraLocations ?? standardLocations(home: home)))
            .filter { seen.insert($0).inserted }
    }

    public func run(_ arguments: [String]) async throws -> Data {
        let call = RunningCall()
        return try await withCheckedThrowingContinuation { continuation in
            call.start(executable: executable, arguments: arguments, timeout: timeout, continuation: continuation)
        }
    }
}

/// One subprocess run. Resumes its continuation exactly once: with stdout
/// when the process has exited and its output is drained, or with
/// `.timedOut` after killing it. A child that inherits stdout and never
/// closes it can't hold the call open past the exit grace period.
private final class RunningCall: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Data, Error>?
    private var output = Data()
    private var reachedEOF = false
    private var exitStatus: Int32?
    private let process = Process()
    private let stdout = Pipe()
    private static let exitGrace: TimeInterval = 0.3

    func start(executable: URL, arguments: [String], timeout: TimeInterval, continuation: CheckedContinuation<Data, Error>) {
        self.continuation = continuation
        process.executableURL = executable
        process.arguments = arguments
        process.standardOutput = stdout
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice

        stdout.fileHandleForReading.readabilityHandler = { [self] handle in
            let chunk = handle.availableData
            lock.lock()
            if chunk.isEmpty { reachedEOF = true } else { output.append(chunk) }
            let done = reachedEOF && exitStatus != nil
            lock.unlock()
            if done { finish() }
        }
        process.terminationHandler = { [self] process in
            lock.lock()
            exitStatus = process.terminationStatus
            let done = reachedEOF
            lock.unlock()
            if done {
                finish()
            } else {
                DispatchQueue.global().asyncAfter(deadline: .now() + Self.exitGrace) { [self] in finish() }
            }
        }

        do {
            try process.run()
        } catch {
            resume(with: .failure(OrcaError.cliUnlaunchable(path: executable.path)))
            return
        }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout) { [self] in
            guard isPending else { return }
            if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            resume(with: .failure(OrcaError.timedOut))
        }
    }

    private var isPending: Bool {
        lock.withLock { continuation != nil }
    }

    private func finish() {
        let (data, status) = lock.withLock { (output, exitStatus ?? 0) }
        if status != 0 && data.isEmpty {
            resume(with: .failure(OrcaError.exitStatus(status)))
        } else {
            // A non-zero exit with JSON still carries `ok: false` and an error code.
            resume(with: .success(data))
        }
    }

    private func resume(with result: Result<Data, Error>) {
        let waiting = lock.withLock { () -> CheckedContinuation<Data, Error>? in
            defer { continuation = nil }
            return continuation
        }
        guard let waiting else { return }
        stdout.fileHandleForReading.readabilityHandler = nil
        try? stdout.fileHandleForReading.close()
        waiting.resume(with: result)
    }
}

/// Looks for `orca` on every call until it finds it, so installing Orca
/// while the pet runs brings the cat back without a restart. An `orca` that
/// stops starting is looked for again on the next call.
public final class LocatingCommandRunner: CommandRunner, @unchecked Sendable {
    private let lock = NSLock()
    private var found: ProcessCommandRunner?
    private let environment: [String: String]
    private let extraLocations: [String]?

    public init(environment: [String: String] = ProcessInfo.processInfo.environment, extraLocations: [String]? = nil) {
        self.environment = environment
        self.extraLocations = extraLocations
    }

    public func run(_ arguments: [String]) async throws -> Data {
        let runner = lock.withLock { () -> ProcessCommandRunner? in
            if found == nil { found = ProcessCommandRunner.locate(environment: environment, extraLocations: extraLocations) }
            return found
        }
        guard let runner else {
            throw OrcaError.cliNotFound(searched: ProcessCommandRunner.candidates(environment: environment, extraLocations: extraLocations))
        }
        do {
            return try await runner.run(arguments)
        } catch OrcaError.cliUnlaunchable(let path) {
            lock.withLock { if found?.executable.path == path { found = nil } }
            throw OrcaError.cliUnlaunchable(path: path)
        }
    }
}
