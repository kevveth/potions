import Foundation

/// Made-up Readings for Demo mode. Each Potion drains steadily, refills and starts
/// again, much faster than a real Window so it can be watched. Codex's Reading
/// also goes Stale for a while in every cycle, as if its checks kept failing.
struct DemoReadingSource {
    /// When Demo mode was switched on. The cycles count from here.
    let startedAt: Date

    /// Codex is Stale for the last `staleSeconds` of every `staleCycle`.
    private let staleCycle: TimeInterval = 90
    private let staleSeconds: TimeInterval = 30

    /// The made-up Reading for the Tool at `now`.
    func reading(for tool: Tool, at now: Date) -> Reading {
        guard tool == .codex, let checksFailedAt = checksFailedAt(now) else {
            return freshReading(for: tool, at: now)
        }
        // The last Reading before the checks failed, made to look already past
        // the Stale age, so Stale shows straight away. Its Levels hold still meanwhile.
        var reading = freshReading(for: tool, at: checksFailedAt)
        reading.takenAt = checksFailedAt - (PotionDisplay.staleAge + 10 * 60)
        return reading
    }

    /// When Codex's current Stale spell began, or nil while it is fresh.
    private func checksFailedAt(_ now: Date) -> Date? {
        let intoCycle = now.timeIntervalSince(startedAt).truncatingRemainder(dividingBy: staleCycle)
        let freshSeconds = staleCycle - staleSeconds
        guard intoCycle >= freshSeconds else { return nil }
        return now - (intoCycle - freshSeconds)
    }

    private func freshReading(for tool: Tool, at now: Date) -> Reading {
        let elapsed = now.timeIntervalSince(startedAt)
        var windows: [Window: WindowReading] = [:]
        for window in Window.allCases {
            let drained = elapsed / secondsToDrain(window) * 100
            let percentUsed = (startingPercentUsed(tool, window) + drained)
                .truncatingRemainder(dividingBy: 100)
            // The countdown shrinks along with the Level, on the real Window's scale.
            let untilRefill = (100 - percentUsed) / 100 * window.length
            windows[window] = WindowReading(
                percentUsed: percentUsed, resetsAt: now + untilRefill
            )
        }
        return Reading(tool: tool, windows: windows, takenAt: now)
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
}
