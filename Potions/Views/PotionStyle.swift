import SwiftUI

/// How the bottles look, chosen in the gear menu's Style submenu. One choice covers every
/// Potion, in the menu bar too. The raw value is what's saved as the preference.
enum PotionStyle: String, CaseIterable, Sendable {
    /// Round, blown glass with a gold ring and a cork.
    case smooth
    /// Cut from flat faces, with a faceted stopper.
    case lowPoly

    /// Where the choice is saved in the app's preferences.
    static let preferenceKey = "potionStyle"

    /// What's shown until the user chooses.
    static let standard = PotionStyle.lowPoly

    /// As the Style submenu shows it.
    var title: String {
        switch self {
        case .smooth: "Smooth"
        case .lowPoly: "Low poly"
        }
    }

    /// The effects made for this style, in menu order. The first is its default.
    var effects: [PotionEffect] {
        switch self {
        case .smooth: [.bubbles, .aurora, .orbs]
        case .lowPoly: [.aurora, .orbs, .crystal]
        }
    }
}

extension AppStorage where Value == PotionEffect {
    /// The effect chosen for a style, saved as a preference, or the style's default if none
    /// is saved. Each style remembers its own. `store` is for tests.
    init(effectOf style: PotionStyle, store: UserDefaults? = nil) {
        self.init(wrappedValue: style.effects[0], "potionEffect.\(style.rawValue)", store: store)
    }
}
