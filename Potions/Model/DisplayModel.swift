import Foundation

/// The share of a Window still unused, from 0 (empty) to 100 (full). The Low rule
/// and the percentage text live here, so every view uses the same ones.
struct Level: Equatable, Sendable {
    let percent: Double

    /// Kept between 0 and 100.
    init(percent: Double) {
        self.percent = min(max(percent, 0), 100)
    }

    static let full = Level(percent: 100)
    static let empty = Level(percent: 0)

    /// Below 20.
    var isLow: Bool { percent < 20 }

    /// Rounded down, so a Low Potion never reads "20%".
    var text: String { "\(Int(percent.rounded(.down)))%" }
}

/// A Refill that is still ahead.
struct UpcomingRefill: Equatable, Sendable {
    var at: Date
    /// Seconds from the display's time to `at`.
    var timeLeft: TimeInterval
}

/// What the UI shows for one Potion.
struct PotionDisplay: Equatable, Sendable {
    var tool: Tool
    var window: Window
    var level: Level
    /// Nil once the Window's reset time has passed: the Potion has refilled, and
    /// the next reset time is unknown until a new Reading arrives.
    var nextRefill: UpcomingRefill?
    /// Seconds from when the Reading was taken to the display's time.
    var readingAge: TimeInterval

    /// A Reading older than this is Stale.
    static let staleAge: TimeInterval = 30 * 60

    /// The Reading may no longer match the Tool's real usage.
    var isStale: Bool { readingAge > Self.staleAge }

    var refillText: String {
        guard let nextRefill else { return "refilled" }
        // Rounded up to whole minutes, so it never reads "0m" while time remains.
        return "refills in \(durationText(minutes: Int((nextRefill.timeLeft / 60).rounded(.up))))"
    }

    /// Such as "as of 40m ago", only when Stale.
    var staleText: String? {
        guard isStale else { return nil }
        return "as of \(durationText(minutes: Int(readingAge / 60))) ago"
    }

    /// The two largest units, such as "2h 14m" or "3d 4h".
    private func durationText(minutes: Int) -> String {
        let (days, hours) = (minutes / 1440, minutes / 60 % 24)
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
}

extension PotionDisplay {
    init(tool: Tool, window: Window, windowReading: WindowReading, takenAt: Date, now: Date) {
        self.tool = tool
        self.window = window
        readingAge = now.timeIntervalSince(takenAt)
        if now < windowReading.resetsAt {
            level = Level(percent: 100 - windowReading.percentUsed)
            nextRefill = UpcomingRefill(
                at: windowReading.resetsAt,
                timeLeft: windowReading.resetsAt.timeIntervalSince(now)
            )
        } else {
            level = .full
        }
    }
}

/// What the menu bar shows for one tiny 5h Potion. It holds only what is drawn
/// there, so a change elsewhere, such as the refill countdown, leaves it equal,
/// while a Refill or a Potion turning Stale changes it.
struct MenuBarPotion: Equatable, Sendable {
    var tool: Tool
    var level: Level
    var isStale: Bool
}

/// Everything the UI shows, worked out from the latest Readings and the current time.
struct DisplayModel: Equatable, Sendable {
    var potions: [PotionDisplay] = []
    /// Tools with no Potions to show. For now, those without a Reading, or whose
    /// Reading has no Windows.
    var hiddenTools: Set<Tool> = Set(Tool.allCases)

    /// No Tool has Potions to show, so the popover shows the setup steps and the
    /// menu bar one empty outline. Demo mode always has Potions.
    var showsSetup: Bool { potions.isEmpty }

    var menuBarPotions: [MenuBarPotion] {
        potions
            .filter { $0.window == .fiveHour }
            .map { MenuBarPotion(tool: $0.tool, level: $0.level, isStale: $0.isStale) }
    }

    func potion(_ tool: Tool, _ window: Window) -> PotionDisplay? {
        potions.first { $0.tool == tool && $0.window == window }
    }
}

extension DisplayModel {
    /// Pure: the same Readings and time always give the same result.
    init(readings: [Tool: Reading], now: Date) {
        for tool in Tool.allCases {
            guard let reading = readings[tool] else { continue }
            for window in Window.allCases {
                guard let windowReading = reading.windows[window] else { continue }
                potions.append(PotionDisplay(
                    tool: tool, window: window, windowReading: windowReading,
                    takenAt: reading.takenAt, now: now
                ))
            }
        }
        hiddenTools.subtract(potions.map(\.tool))
    }
}
