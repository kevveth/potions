import Foundation

/// Made-up Readings for Demo mode. Each Potion drains steadily, refills and starts
/// again, much faster than a real Window so it can be watched.
struct DemoReadingSource {
    let startedAt: Date

    func reading(for tool: Tool, at now: Date) -> Reading {
        let elapsed = now.timeIntervalSince(startedAt)
        var windows: [Window: WindowReading] = [:]
        for window in Window.allCases {
            let drained = elapsed / secondsToDrain(window) * 100
            let percentUsed = (startingPercentUsed(tool, window) + drained)
                .truncatingRemainder(dividingBy: 100)
            // The countdown shrinks along with the Level, on the real Window's scale.
            let untilRefill = (100 - percentUsed) / 100 * realLength(of: window)
            windows[window] = WindowReading(
                percentUsed: percentUsed, resetsAt: now + untilRefill
            )
        }
        return Reading(tool: tool, windows: windows)
    }

    /// Different starting points, so the Potions don't move in step and a Low one
    /// appears soon.
    private func startingPercentUsed(_ tool: Tool, _ window: Window) -> Double {
        switch (tool, window) {
        case (.claude, .fiveHour): 28
        case (.claude, .sevenDay): 45
        case (.codex, .fiveHour): 74
        case (.codex, .sevenDay): 85
        }
    }

    private func secondsToDrain(_ window: Window) -> TimeInterval {
        switch window {
        case .fiveHour: 120
        case .sevenDay: 360
        }
    }

    private func realLength(of window: Window) -> TimeInterval {
        switch window {
        case .fiveHour: 5 * 3600
        case .sevenDay: 7 * 86_400
        }
    }
}
