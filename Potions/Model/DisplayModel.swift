import Foundation

/// What the UI shows for one Potion.
struct PotionDisplay: Equatable, Sendable {
    var tool: Tool
    var window: Window
    /// The share of the Window still unused, from 0 (empty) to 100 (full).
    var level: Double
    /// When the Window next resets. Nil once that time has passed: the Potion has
    /// refilled, and the next reset time is unknown until a new Reading arrives.
    var refillsAt: Date?
    /// Seconds from the display's time to `refillsAt`.
    var timeUntilRefill: TimeInterval?

    /// The Level has dropped below 20.
    var isLow: Bool { level < 20 }

    /// Rounded down, so a Low Potion never reads "20%".
    var levelText: String { "\(Int(level.rounded(.down)))%" }

    var refillText: String {
        guard let timeUntilRefill else { return "refilled" }
        // Rounded up to whole minutes, so it never reads "0m" while time remains.
        let minutes = Int((timeUntilRefill / 60).rounded(.up))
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
            level = min(max(100 - windowReading.percentUsed, 0), 100)
            refillsAt = windowReading.resetsAt
            timeUntilRefill = windowReading.resetsAt.timeIntervalSince(now)
        } else {
            level = 100
        }
    }
}

/// What the menu bar shows for one tiny 5h Potion: only what is visible there,
/// so the menu-bar image is rebuilt only when it would look different.
struct MenuBarPotion: Equatable, Sendable {
    var tool: Tool
    var level: Double
    var isLow: Bool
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
            .map { MenuBarPotion(tool: $0.tool, level: $0.level, isLow: $0.isLow) }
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
