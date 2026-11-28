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

    var refillText: String {
        guard let nextRefill else { return "refilled" }
        // Rounded up to whole minutes, so it never reads "0m" while time remains.
        let minutes = Int((nextRefill.timeLeft / 60).rounded(.up))
        let (days, hours) = (minutes / 1440, minutes / 60 % 24)
        if days > 0 { return "refills in \(days)d \(hours)h" }
        if hours > 0 { return "refills in \(hours)h \(minutes % 60)m" }
        return "refills in \(minutes)m"
    }
}

extension PotionDisplay {
    init(tool: Tool, window: Window, windowReading: WindowReading, now: Date) {
        self.tool = tool
        self.window = window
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
/// there, so a change elsewhere, such as the refill countdown, leaves it equal.
struct MenuBarPotion: Equatable, Sendable {
    var tool: Tool
    var level: Level
}

/// Everything the UI shows, worked out from the latest Readings and the current time.
struct DisplayModel: Equatable, Sendable {
    var potions: [PotionDisplay] = []
    /// Tools with no Potions to show. For now, those without a Reading, or whose
    /// Reading has no Windows.
    var hiddenTools: Set<Tool> = Set(Tool.allCases)

    var menuBarPotions: [MenuBarPotion] {
        potions
            .filter { $0.window == .fiveHour }
            .map { MenuBarPotion(tool: $0.tool, level: $0.level) }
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
                    tool: tool, window: window, windowReading: windowReading, now: now
                ))
            }
        }
        hiddenTools.subtract(potions.map(\.tool))
    }
}
