import Foundation

/// Whether anyone can be looking at the screen, for choosing the poll rate.
public struct PowerState: Equatable, Sendable {
    public var screensAsleep: Bool
    public var sessionInactive: Bool

    public init(screensAsleep: Bool = false, sessionInactive: Bool = false) {
        self.screensAsleep = screensAsleep
        self.sessionInactive = sessionInactive
    }

    /// Reads the current session from `CGSessionCopyCurrentDictionary()`:
    /// inactive when the screen is locked or another user has the console.
    /// Missing info counts as active, so polling never slows by mistake.
    public init(sessionInfo: [String: Any]?) {
        func flag(_ key: String) -> Bool? { (sessionInfo?[key] as? NSNumber)?.boolValue }
        let locked = flag("CGSSessionScreenIsLocked") ?? false
        let onConsole = flag("kCGSSessionOnConsoleKey") ?? true
        self.init(sessionInactive: locked || !onConsole)
    }

    public var isIdle: Bool { screensAsleep || sessionInactive }

    mutating func apply(_ event: PowerEvent) {
        switch event {
        case .screensDidSleep: screensAsleep = true
        case .screensDidWake: screensAsleep = false
        case .sessionDidResignActive: sessionInactive = true
        case .sessionDidBecomeActive: sessionInactive = false
        }
    }
}

/// Workspace notifications that change `PowerState`.
public enum PowerEvent: Sendable {
    case screensDidSleep, screensDidWake, sessionDidResignActive, sessionDidBecomeActive
}
