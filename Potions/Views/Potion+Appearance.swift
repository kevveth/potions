import SwiftUI

extension Tool {
    var name: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        }
    }

    /// Claude is amber, turning red when Low. Codex is teal, turning violet when Low.
    /// The teal is as bright as the amber, so both read equally well when tiny.
    func liquidColor(isLow: Bool) -> Color {
        switch (self, isLow) {
        case (.claude, false): Color(red: 0.98, green: 0.67, blue: 0.08)
        case (.claude, true): Color(red: 0.91, green: 0.18, blue: 0.15)
        case (.codex, false): Color(red: 0.10, green: 0.82, blue: 0.76)
        case (.codex, true): Color(red: 0.58, green: 0.31, blue: 0.91)
        }
    }
}

extension Window {
    var shortName: String {
        switch self {
        case .fiveHour: "5h"
        case .sevenDay: "7d"
        }
    }
}
