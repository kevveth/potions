import SwiftUI

/// A colour preset for a Tool's Potions, chosen in the gear menu's Colours submenu.
/// Each preset brings its own Low colour, so a Low Potion always stands out from its
/// usual colour. The raw value is what's saved as the preference.
enum PotionColor: String, CaseIterable {
    case amber, teal, rose, green, blue, violet

    /// As the Colours submenu shows it.
    var title: String { rawValue.capitalized }

    /// The liquid's colour. On a light menu bar the usual colour is deeper, so it
    /// doesn't wash out. Each bright colour is about as bright as the amber, so every
    /// preset reads equally well when tiny.
    func liquid(isLow: Bool, onLightBar: Bool = false) -> Color {
        if isLow { return low }
        return onLightBar ? deep : bright
    }

    private var bright: Color {
        switch self {
        case .amber: Color(red: 0.98, green: 0.67, blue: 0.08)
        case .teal: Color(red: 0.10, green: 0.82, blue: 0.76)
        case .rose: Color(red: 0.98, green: 0.48, blue: 0.66)
        case .green: Color(red: 0.36, green: 0.85, blue: 0.33)
        case .blue: Color(red: 0.30, green: 0.62, blue: 1.00)
        case .violet: Color(red: 0.69, green: 0.52, blue: 1.00)
        }
    }

    private var deep: Color {
        switch self {
        case .amber: Color(red: 0.85, green: 0.50, blue: 0.00)
        case .teal: Color(red: 0.00, green: 0.55, blue: 0.52)
        case .rose: Color(red: 0.85, green: 0.25, blue: 0.47)
        case .green: Color(red: 0.15, green: 0.60, blue: 0.15)
        case .blue: Color(red: 0.10, green: 0.40, blue: 0.85)
        case .violet: Color(red: 0.50, green: 0.30, blue: 0.88)
        }
    }

    /// Amber and Violet turn red, Teal violet, Rose crimson, Green orange and Blue magenta.
    private var low: Color {
        switch self {
        case .amber, .violet: Color(red: 0.91, green: 0.18, blue: 0.15)
        case .teal: Color(red: 0.58, green: 0.31, blue: 0.91)
        case .rose: Color(red: 0.75, green: 0.05, blue: 0.20)
        case .green: Color(red: 0.98, green: 0.50, blue: 0.10)
        case .blue: Color(red: 0.88, green: 0.20, blue: 0.78)
        }
    }

    /// The preset saved for a Tool, or its default if none is saved.
    static func chosen(for tool: Tool, in defaults: UserDefaults = .standard) -> PotionColor {
        defaults.string(forKey: tool.colorKey).flatMap(PotionColor.init) ?? tool.defaultColor
    }
}

extension Tool {
    /// Claude is Amber and Codex Teal until the user picks another preset.
    var defaultColor: PotionColor {
        switch self {
        case .claude: .amber
        case .codex: .teal
        }
    }

    /// The preference key holding the Tool's chosen preset.
    var colorKey: String { "potionColor.\(cliName)" }
}
