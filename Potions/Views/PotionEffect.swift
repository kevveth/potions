/// What moves inside the popover's Potions, chosen in the gear menu's Effect submenu.
/// Each `PotionStyle` offers its own few, and one choice covers every Potion. The raw
/// value is what's saved as the preference. The menu bar's tiny Potions show no effect.
enum PotionEffect: String, CaseIterable {
    case bubbles, aurora, orbs, crystal

    /// As the Effect submenu shows it.
    var title: String { rawValue.capitalized }

    /// How the shaders tell the effects apart.
    var shaderIndex: Float {
        switch self {
        case .aurora: 0
        case .orbs: 1
        case .crystal: 2
        case .bubbles: 3
        }
    }
}
