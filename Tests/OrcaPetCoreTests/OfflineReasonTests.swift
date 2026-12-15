import XCTest
import OrcaPetCore

/// What the grey cat's menu says went wrong, and what to do about it.
@MainActor
final class OfflineReasonTests: XCTestCase {
    private func reason(after reply: FakeRunner.Reply) async -> OfflineReason? {
        let model = PetModel(client: OrcaClient(runner: FakeRunner(["agent list": reply])))
        await model.refresh()
        XCTAssertEqual(model.mood, .offline)
        return model.offlineReason
    }

    func testAMissingCliSaysWhereToInstallOrcaAndWhereItLooked() async {
        let searched = ["/usr/bin/orca", "/Applications/Orca.app/Contents/Resources/bin/orca"]
        let reason = await reason(after: .failure(OrcaError.cliNotFound(searched: searched)))

        XCTAssertEqual(reason, OfflineReason(
            title: "找不到 orca 命令 / orca CLI not found",
            nextStep: "安装 Orca 到应用程序 / Put Orca in Applications",
            searchedPaths: searched
        ))
    }

    func testAnOrcaThatCannotStartSaysToReinstallIt() async {
        let reason = await reason(after: .failure(OrcaError.cliUnlaunchable(path: "/Applications/Orca.app/Contents/Resources/bin/orca")))

        XCTAssertEqual(reason, OfflineReason(title: "orca 无法启动 / orca could not start", nextStep: "重新安装 Orca / Reinstall Orca"))
    }

    func testOrcaNotRunningSaysToOpenIt() async {
        let reason = await reason(after: .fixture("error"))

        XCTAssertEqual(reason, OfflineReason(title: "Orca 没在运行 / Orca is not running", nextStep: "请打开 Orca / Open Orca"))
    }

    func testAnotherOrcaErrorShowsItsReadableText() async {
        // The message only repeats the code, so the text comes from nextSteps, cut to 50 columns.
        let reason = await reason(after: .fixture("terminal-handle-stale"))

        XCTAssertEqual(reason, OfflineReason(
            title: "Orca 报错 / Orca returned an error",
            nextStep: "Terminal handles belong to the Orca server that i…"
        ))
    }

    func testAnOrcaErrorWithNoTextShowsItsCode() async {
        let reason = await reason(after: .text(#"{"ok": false, "error": {"code": "boom"}}"#))

        XCTAssertEqual(reason, OfflineReason(title: "Orca 报错 / Orca returned an error", nextStep: "boom"))
    }

    func testAnOrcaErrorWithAnEmptyCodeStillSaysWhatToDo() async {
        let reason = await reason(after: .text(#"{"ok": false, "error": {"code": ""}}"#))

        XCTAssertEqual(reason, OfflineReason(title: "Orca 报错 / Orca returned an error", nextStep: "请打开 Orca 再试 / Open Orca and try again"))
    }

    func testATimeoutSuggestsReopeningOrca() async {
        let reason = await reason(after: .failure(OrcaError.timedOut))

        XCTAssertEqual(reason, OfflineReason(title: "orca 没有响应 / orca timed out", nextStep: "试试重开 Orca / Try reopening Orca"))
    }

    func testANonZeroExitSaysToOpenOrcaFirst() async {
        let reason = await reason(after: .failure(OrcaError.exitStatus(3)))

        XCTAssertEqual(reason, OfflineReason(title: "orca 退出码 3 / orca exited with 3", nextStep: "请先打开 Orca / Open Orca first"))
    }

    func testUnreadableOutputSuggestsAnUpdate() async {
        let reason = await reason(after: .text("not json"))

        XCTAssertEqual(reason, OfflineReason(
            title: "看不懂 orca 的输出 / Unreadable orca output",
            nextStep: "更新 Orca 或橘猫 / Update Orca or the pet"
        ))
    }

    func testTheReasonGoesAwayWhenOrcaComesBack() async {
        let runner = FakeRunner(["agent list": .failure(OrcaError.timedOut)])
        let model = PetModel(client: OrcaClient(runner: runner))
        await model.refresh()
        XCTAssertNotNil(model.offlineReason)

        runner.set("agent list", .fixture("agent-list"))
        await model.refresh()

        XCTAssertEqual(model.mood, .alert(3))
        XCTAssertNil(model.offlineReason)
    }

    func testTheReasonFollowsTheLatestFailure() async {
        let runner = FakeRunner(["agent list": .failure(OrcaError.timedOut)])
        let model = PetModel(client: OrcaClient(runner: runner))
        await model.refresh()
        runner.set("agent list", .fixture("error"))
        await model.refresh()

        XCTAssertEqual(model.offlineReason?.title, "Orca 没在运行 / Orca is not running")
    }

    func testTheStatusLineSaysTheCatKeepsRetrying() {
        XCTAssertEqual(PetMood.offline.statusText, "连不上 Orca，会自动重试，不用重启 / Can't reach Orca; retrying, no restart needed")
    }
}
