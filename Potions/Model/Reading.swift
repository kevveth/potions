import Foundation

/// An AI coding assistant whose usage is shown. Each Tool's facts live in `facts`
/// below, and its `LiveReadingSource` finds its CLI, asks it for a Reading and
/// parses the reply, so adding a Tool means a case here and a source.
enum Tool: CaseIterable, Sendable {
    case claude, codex

    /// As the popover and VoiceOver show it.
    var name: String { facts.name }

    /// The name of the Tool's CLI.
    var cliName: String { facts.cliName }

    /// The colour preset its Potions use until the user picks another.
    var defaultColor: PotionColor { facts.defaultColor }

    private var facts: (name: String, cliName: String, defaultColor: PotionColor) {
        switch self {
        case .claude: ("Claude", "claude", .amber)
        case .codex: ("Codex", "codex", .green)
        }
    }
}

/// A rolling usage limit a Tool enforces.
/// (SwiftUI also has a `Window` type; inside this app the name means this one.)
enum Window: CaseIterable, Sendable {
    case fiveHour, sevenDay

    /// As the popover shows it, such as "5h".
    var shortName: String {
        switch self {
        case .fiveHour: "5h"
        case .sevenDay: "7d"
        }
    }

    /// How long the Window lasts before it resets.
    var length: TimeInterval {
        switch self {
        case .fiveHour: 5 * 3600
        case .sevenDay: 7 * 86_400
        }
    }
}

/// What one Reading says about one Window.
struct WindowReading: Equatable, Sendable {
    /// 0 (nothing used) to 100 (limit reached).
    var percentUsed: Double
    /// Nil while no Window is running: nothing has been used since the last one
    /// ended, so it is full and its reset time is not set yet.
    var resetsAt: Date?
}

/// One observation of a Tool's Windows, taken at a known moment.
struct Reading: Equatable, Sendable {
    var tool: Tool
    var windows: [Window: WindowReading]
    /// When the Reading was taken. Stale is worked out from it.
    var takenAt: Date
}
