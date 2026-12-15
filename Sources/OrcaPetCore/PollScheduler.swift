import Foundation

/// Arms the repeating poll timer. The app uses `RunLoopPollScheduler`; tests
/// pass a fake that records each interval and fires ticks by hand.
@MainActor
public protocol PollScheduler {
    func every(_ interval: TimeInterval, _ tick: @escaping @MainActor () -> Void) -> PollTimer
}

/// A timer armed by a `PollScheduler`.
@MainActor
public protocol PollTimer: AnyObject {
    func cancel()
}

/// Repeating `Timer` on the main run loop, in common modes so it keeps
/// ticking while a menu is open.
public struct RunLoopPollScheduler: PollScheduler {
    nonisolated public init() {}

    public func every(_ interval: TimeInterval, _ tick: @escaping @MainActor () -> Void) -> PollTimer {
        let timer = Timer(timeInterval: interval, repeats: true) { _ in
            MainActor.assumeIsolated { tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        return RunLoopPollTimer(timer: timer)
    }
}

private final class RunLoopPollTimer: PollTimer {
    private let timer: Timer
    init(timer: Timer) { self.timer = timer }
    func cancel() { timer.invalidate() }
}
