import AppKit
import ServiceManagement

/// The right-click menu: launch at login, snooze and quit.
@MainActor
enum SettingsMenu {
    static func make(onSnooze: @escaping (TimeInterval) -> Void) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        let login = ClosureMenuItem(title: "登录时启动 / Launch at login") { toggleLaunchAtLogin() }
        if Bundle.main.bundleIdentifier == nil {
            // SMAppService needs a real app bundle; `swift run` has none.
            login.title = "登录时启动（需用 .app 运行）/ Launch at login (needs the .app)"
            login.isEnabled = false
        } else {
            switch SMAppService.mainApp.status {
            case .enabled: login.state = .on
            case .requiresApproval: login.state = .mixed
            default: login.state = .off
            }
        }
        menu.addItem(login)
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "暂停 30 分钟 / Snooze 30 min") { onSnooze(30 * 60) })
        menu.addItem(ClosureMenuItem(title: "暂停 1 小时 / Snooze 1 hour") { onSnooze(60 * 60) })
        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem(title: "退出 / Quit") { NSApp.terminate(nil) })
        return menu
    }

    private static func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            default:
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法更改登录时启动 / Couldn't change Launch at login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
