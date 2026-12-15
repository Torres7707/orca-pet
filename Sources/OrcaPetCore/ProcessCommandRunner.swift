import Foundation

/// Runs the real `orca` binary as a subprocess.
public struct ProcessCommandRunner: CommandRunner {
    public let executable: URL
    public let timeout: TimeInterval

    public init(executable: URL, timeout: TimeInterval = 15) {
        self.executable = executable
        self.timeout = timeout
    }

    /// Finds `orca`: on `PATH` first, then inside the Orca app bundle. Apps
    /// started from Finder get a minimal `PATH`, so the bundle paths matter.
    public static func locate(environment: [String: String] = ProcessInfo.processInfo.environment) -> ProcessCommandRunner? {
        let fileManager = FileManager.default
        let pathDirectories = (environment["PATH"] ?? "").split(separator: ":").map(String.init)
        let home = environment["HOME"] ?? NSHomeDirectory()
        let candidates = pathDirectories.map { "\($0)/orca" } + [
            "/Applications/Orca.app/Contents/Resources/bin/orca",
            "\(home)/Applications/Orca.app/Contents/Resources/bin/orca",
            "/opt/homebrew/bin/orca",
            "/usr/local/bin/orca",
        ]
        guard let path = candidates.first(where: { fileManager.isExecutableFile(atPath: $0) }) else { return nil }
        return ProcessCommandRunner(executable: URL(fileURLWithPath: path))
    }

    public func run(_ arguments: [String]) async throws -> Data {
        let executable = executable
        let timeout = timeout
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                let process = Process()
                process.executableURL = executable
                process.arguments = arguments
                let stdout = Pipe()
                process.standardOutput = stdout
                process.standardError = FileHandle.nullDevice
                process.standardInput = FileHandle.nullDevice
                do {
                    try process.run()
                } catch {
                    continuation.resume(throwing: OrcaError.cliNotFound)
                    return
                }
                let killer = DispatchWorkItem { if process.isRunning { process.terminate() } }
                DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
                // Read before waiting so a full pipe can't block the child.
                let data = stdout.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                killer.cancel()
                if process.terminationStatus != 0 && data.isEmpty {
                    continuation.resume(throwing: OrcaError.exitStatus(process.terminationStatus))
                } else {
                    // A non-zero exit with JSON still carries `ok: false` and an error code.
                    continuation.resume(returning: data)
                }
            }
        }
    }
}

/// Used when `orca` can't be found: every call fails, so the cat shows offline.
public struct MissingCommandRunner: CommandRunner {
    public init() {}
    public func run(_ arguments: [String]) async throws -> Data {
        throw OrcaError.cliNotFound
    }
}
