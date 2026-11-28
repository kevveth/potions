import Foundation

extension Window {
    /// As the popover shows it, such as "5h".
    var shortName: String {
        switch self {
        case .fiveHour: "5h"
        case .sevenDay: "7d"
        }
    }
}
