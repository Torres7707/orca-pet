import XCTest
import OrcaPetCore

/// Exercises the real subprocess adapter with small shell scripts standing in for `orca`.
final class ProcessCommandRunnerTests: XCTestCase {
    private func script(_ body: String) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fake-orca-\(UUID().uuidString)")
        try "#!/bin/sh\n\(body)\n".write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        addTeardownBlock { try? FileManager.default.removeItem(at: url) }
        return url
    }

    func testReturnsStdoutAndPassesArguments() async throws {
        let runner = ProcessCommandRunner(executable: try script(#"echo "$@""#))
        let output = try await runner.run(["agent", "list", "--json"])
        XCTAssertEqual(String(decoding: output, as: UTF8.self), "agent list --json\n")
    }

    func testAHungCliTimesOutInsteadOfFreezingThePet() async throws {
        // The child keeps stdout open even after its parent is killed.
        let runner = ProcessCommandRunner(executable: try script("sleep 30 &\nsleep 30"), timeout: 0.5)
        let started = Date()
        do {
            _ = try await runner.run([])
            XCTFail("expected a timeout")
        } catch {
            XCTAssertEqual(error as? OrcaError, .timedOut)
        }
        XCTAssertLessThan(Date().timeIntervalSince(started), 5)
    }

    func testFindsOrcaInstalledAfterLaunch() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("bin-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        let runner = LocatingCommandRunner(environment: ["PATH": directory.path, "HOME": directory.path], extraLocations: [])

        do {
            _ = try await runner.run(["x"])
            XCTFail("expected cliNotFound")
        } catch {
            XCTAssertEqual(error as? OrcaError, .cliNotFound(searched: [directory.appendingPathComponent("orca").path]))
        }

        let orca = directory.appendingPathComponent("orca")
        try FileManager.default.copyItem(at: try script("echo found"), to: orca)
        let output = try await runner.run(["x"])
        XCTAssertEqual(String(decoding: output, as: UTF8.self), "found\n")
    }

    func testAMissingOrcaSaysWhereItLookedOnPathThenTheUsualPlaces() async {
        let runner = LocatingCommandRunner(
            environment: ["PATH": "/nowhere/bin:/nowhere/sbin:/nowhere/bin", "HOME": "/nowhere"],
            extraLocations: ["/nowhere/Orca.app/orca", "/nowhere/sbin/orca"]
        )

        do {
            _ = try await runner.run(["x"])
            XCTFail("expected cliNotFound")
        } catch {
            // In search order, each path once.
            XCTAssertEqual(error as? OrcaError, .cliNotFound(searched: [
                "/nowhere/bin/orca",
                "/nowhere/sbin/orca",
                "/nowhere/Orca.app/orca",
            ]))
        }
    }

    func testAnOrcaThatCannotStartIsNotReportedAsMissing() async throws {
        let runner = ProcessCommandRunner(executable: try script("").deletingLastPathComponent().appendingPathComponent("no-such-orca"))
        let broken = try script("echo never")
        try "#!/nonexistent/interpreter\necho never\n".write(to: broken, atomically: true, encoding: .utf8)

        for runner in [runner, ProcessCommandRunner(executable: broken)] {
            do {
                _ = try await runner.run([])
                XCTFail("expected cliUnlaunchable")
            } catch {
                XCTAssertEqual(error as? OrcaError, .cliUnlaunchable(path: runner.executable.path))
            }
        }
    }

    func testADirectoryNamedOrcaIsNotTheCli() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("bin-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory.appendingPathComponent("orca"), withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: directory) }

        XCTAssertNil(ProcessCommandRunner.locate(environment: ["PATH": directory.path, "HOME": directory.path], extraLocations: []))
    }

    func testAnOrcaThatStopsStartingIsLookedForAgain() async throws {
        let first = FileManager.default.temporaryDirectory.appendingPathComponent("bin-\(UUID().uuidString)")
        let second = FileManager.default.temporaryDirectory.appendingPathComponent("bin-\(UUID().uuidString)")
        for directory in [first, second] {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            addTeardownBlock { try? FileManager.default.removeItem(at: directory) }
        }
        let broken = first.appendingPathComponent("orca")
        try FileManager.default.copyItem(at: try script("echo first"), to: broken)
        try FileManager.default.copyItem(at: try script("echo second"), to: second.appendingPathComponent("orca"))
        let runner = LocatingCommandRunner(environment: ["PATH": "\(first.path):\(second.path)", "HOME": first.path], extraLocations: [])
        _ = try await runner.run([])

        // Orca moved away after the pet found it.
        try FileManager.default.removeItem(at: broken)
        do {
            _ = try await runner.run([])
            XCTFail("expected cliUnlaunchable")
        } catch {
            XCTAssertEqual(error as? OrcaError, .cliUnlaunchable(path: broken.path))
        }

        let output = try await runner.run([])
        XCTAssertEqual(String(decoding: output, as: UTF8.self), "second\n")
    }
}
