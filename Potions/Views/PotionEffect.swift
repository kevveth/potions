/// What moves inside the popover's Potions, chosen in the gear menu's Effect submenu.
/// One choice covers every Potion. The raw value is what's saved as the preference.
/// The menu bar's tiny Potions show no effect.
enum PotionEffect: String, CaseIterable {
    case aurora, orbs, crystal

    /// Where the choice is saved in the app's preferences.
    static let preferenceKey = "potionEffect"

    /// As the Effect submenu shows it.
    var title: String { rawValue.capitalized }

    /// How `PotionShader` tells the effects apart.
    var shaderIndex: Float {
        switch self {
        case .aurora: 0
        case .orbs: 1
        case .crystal: 2
        }
    }
}
