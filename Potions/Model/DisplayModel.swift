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

    /// The Level reads "0%" even if a fraction of a percent remains.
    var readsZero: Bool { percent < 1 }
}

/// What the UI shows for one Potion.
struct PotionDisplay: Equatable, Sendable {
    var tool: Tool
    var window: Window
    var level: Level
    /// Nil once the Window's reset time has passed, or while no Window is running:
    /// the Potion is full, and the next reset time is unknown until the Tool is
    /// used and a new Reading arrives.
    var nextRefill: Date?
    /// The time until the Refill, such as "2h 40m". Nil when the Potion is full.
    var refillTimeLeft: String?
    /// The Refill's clock time, such as "3:40 PM". Nil when the Potion is full.
    var refillClock: String?
    /// Seconds from when the Reading was taken to the display's time.
    var readingAge: TimeInterval

    /// A Reading older than this is Stale.
    static let staleAge: TimeInterval = 30 * 60

    /// The Reading may no longer match the Tool's real usage.
    var isStale: Bool { readingAge > Self.staleAge }

    /// Such as "as of 40m ago", only when Stale.
    var staleText: String? {
        guard isStale else { return nil }
        return "as of \(Self.durationText(minutes: Int(readingAge / 60))) ago"
    }

    /// The popover's first line for the Potion, such as "42% left".
    var headline: String { "\(level.text) left" }

    /// What VoiceOver calls the Potion, such as "Claude 5h".
    var spokenLabel: String { "\(tool.name) \(window.shortName)" }

    /// The popover's second line, such as "5h · refills 3:40 PM".
    var windowDetail: String {
        [window.shortName, refillClock.map { "refills \($0)" }].compactMap { $0 }.joined(separator: " · ")
    }

    /// The time until the Refill on hover, such as "refills in 2h 40m", or "full".
    var refillText: String { refillTimeLeft.map { "refills in \($0)" } ?? "full" }

    /// What VoiceOver reads: the popover's text, minus the Window name that
    /// `spokenLabel` already says, plus the time until the Refill from the hover.
    /// Such as "42% left, refills 3:40 PM, in 2h 40m, as of 40m ago", or
    /// "100% left, full" when no Refill is ahead.
    var spokenValue: String {
        let refill = refillClock.flatMap { clock in
            refillTimeLeft.map { "refills \(clock), in \($0)" }
        } ?? "full"
        return [headline, refill, staleText].compactMap { $0 }.joined(separator: ", ")
    }

    /// The two largest units, such as "2h 14m" or "3d 4h".
    private static func durationText(minutes: Int) -> String {
        let (days, hours) = (minutes / 1440, minutes / 60 % 24)
        if days > 0 { return "\(days)d \(hours)h" }
        if hours > 0 { return "\(hours)h \(minutes % 60)m" }
        return "\(minutes)m"
    }
}

extension PotionDisplay {
    /// Works out what one Window's Potion shows at `now`: its Level, its Refill's
    /// clock time and the time until then, and whether its Reading is Stale. A Window whose Refill has passed shows full.
    init(
        tool: Tool, window: Window, windowReading: WindowReading, takenAt: Date, now: Date,
        calendar: Calendar, locale: Locale
    ) {
        self.tool = tool
        self.window = window
        readingAge = now.timeIntervalSince(takenAt)
        if let resetsAt = windowReading.resetsAt, now < resetsAt {
            level = Level(percent: 100 - windowReading.percentUsed)
            nextRefill = resetsAt
            let minutes = Int(ceil(resetsAt.timeIntervalSince(now) / 60))
            refillTimeLeft = Self.durationText(minutes: minutes)
            refillClock = Self.refillClock(
                at: resetsAt, now: now, calendar: calendar, locale: locale
            )
        } else {
            // Refilled, or no Window running: full until the Tool is used again.
            level = .full
            refillTimeLeft = nil
            refillClock = nil
        }
    }

    private static func refillClock(
        at date: Date, now: Date, calendar: Calendar, locale: Locale
    ) -> String {
        let seconds = date.timeIntervalSinceReferenceDate
        let minute = Date(timeIntervalSinceReferenceDate: floor((seconds + 30) / 60) * 60)
        let template = calendar.isDate(minute, inSameDayAs: now) ? "jmm" : "EEEjmm"
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = DateFormatter.dateFormat(fromTemplate: template, options: 0, locale: locale)
        let time = formatter.string(from: minute).replacingOccurrences(of: "\u{202F}", with: " ")
        return time
    }
}

/// What the menu bar shows for one Tool: whichever of its Potions is closest to empty.
struct MenuBarPotion: Equatable, Sendable {
    var tool: Tool
    var window: Window
    var level: Level
    var isStale: Bool

    /// Such as "Claude 5h 42%", with ", stale" added when Stale.
    var spokenText: String {
        "\(tool.name) \(window.shortName) \(level.text)\(isStale ? ", stale" : "")"
    }
}

/// Everything the UI shows, worked out from the latest Readings and the current time.
struct DisplayModel: Equatable, Sendable {
    var potions: [PotionDisplay] = []
    /// Tools with no Potions to show. For now, those without a Reading, or whose
    /// Reading has no Windows.
    var hiddenTools: Set<Tool> = Set(Tool.allCases)

    /// One per Tool with a Reading: its Potion with the lowest Level, because that Window
    /// is the one that will stop the user first. A tie shows the 5h one. Some plans have
    /// only a 7d Window, so a Tool never needs a 5h one to be shown.
    var menuBarPotions: [MenuBarPotion] {
        Tool.allCases.compactMap { tool in
            // `min` keeps the first of equals, and the 5h Potion comes first.
            potions.filter { $0.tool == tool }
                .min { $0.level.percent < $1.level.percent }
                .map { MenuBarPotion(tool: tool, window: $0.window, level: $0.level, isStale: $0.isStale) }
        }
    }

    /// What VoiceOver reads for the whole menu-bar item.
    var menuBarSpokenText: String {
        guard !menuBarPotions.isEmpty else { return "Potions: no limits to show" }
        return menuBarPotions.map(\.spokenText).joined(separator: ", ")
    }

    func potion(_ tool: Tool, _ window: Window) -> PotionDisplay? {
        potions.first { $0.tool == tool && $0.window == window }
    }
}

extension DisplayModel {
    /// Pure given the Readings, time, calendar and locale.
    init(
        readings: [Tool: Reading], now: Date,
        calendar: Calendar = .autoupdatingCurrent, locale: Locale = .autoupdatingCurrent
    ) {
        for tool in Tool.allCases {
            guard let reading = readings[tool] else { continue }
            for window in Window.allCases {
                guard let windowReading = reading.windows[window] else { continue }
                potions.append(PotionDisplay(
                    tool: tool, window: window, windowReading: windowReading,
                    takenAt: reading.takenAt, now: now, calendar: calendar, locale: locale
                ))
            }
        }
        hiddenTools.subtract(potions.map(\.tool))
    }
}
