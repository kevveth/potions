import SwiftUI

extension Tool {
    var name: String {
        switch self {
        case .claude: "Claude"
        case .codex: "Codex"
        }
    }

    /// Claude is amber, turning red when Low. Codex is teal, turning violet when Low.
    func liquidColor(isLow: Bool) -> Color {
        switch (self, isLow) {
        case (.claude, false): Color(red: 0.98, green: 0.67, blue: 0.08)
        case (.claude, true): Color(red: 0.91, green: 0.18, blue: 0.15)
        case (.codex, false): Color(red: 0.07, green: 0.68, blue: 0.66)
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
