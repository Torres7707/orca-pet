import Foundation
import OrcaPetCore

/// Stands in for the run-loop timer: records every timer `PetModel` arms and
/// lets the test fire the live one.
@MainActor
final class FakePollScheduler: PollScheduler {
    final class Armed: PollTimer {
        let interval: TimeInterval
        let tick: @MainActor () -> Void
        private(set) var isCancelled = false

        init(interval: TimeInterval, tick: @escaping @MainActor () -> Void) {
            self.interval = interval
            self.tick = tick
        }

        func cancel() { isCancelled = true }
    }

    private(set) var armed: [Armed] = []

    /// Intervals of the timers that are still running.
    var liveIntervals: [TimeInterval] { armed.filter { !$0.isCancelled }.map(\.interval) }

    func every(_ interval: TimeInterval, _ tick: @escaping @MainActor () -> Void) -> PollTimer {
        let timer = Armed(interval: interval, tick: tick)
        armed.append(timer)
        return timer
    }

    /// Fires every live timer once.
    func fire() {
        for timer in armed where !timer.isCancelled { timer.tick() }
    }
}
