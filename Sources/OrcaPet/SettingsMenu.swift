import AppKit
import ServiceManagement

/// The right-click menu: launch at login and quit.
@MainActor
enum SettingsMenu {
    static func make() -> NSMenu {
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
