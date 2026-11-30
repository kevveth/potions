import AppKit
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
        let shades = shades
        if isLow { return shades.low }
        return onLightBar ? shades.deep : shades.bright
    }

    /// A filled circle in the preset's colour, for the Colours submenu. A menu draws
    /// SwiftUI symbols in one colour, so this is a non-template image.
    var swatch: NSImage {
        let fill = NSColor(liquid(isLow: false))
        let image = NSImage(size: NSSize(width: 12, height: 12), flipped: false) { rect in
            fill.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }

    /// A preset's three colours: usual, usual on a light menu bar, and Low.
    private struct Shades {
        var bright: Color
        var deep: Color
        var low: Color
    }

    /// Amber and Violet turn red when Low, Teal violet, Rose crimson, Green orange and
    /// Blue magenta.
    private var shades: Shades {
        let red = Color(red: 0.91, green: 0.18, blue: 0.15)
        return switch self {
        case .amber: Shades(
            bright: Color(red: 0.98, green: 0.67, blue: 0.08),
            deep: Color(red: 0.85, green: 0.50, blue: 0.00), low: red)
        case .teal: Shades(
            bright: Color(red: 0.10, green: 0.82, blue: 0.76),
            deep: Color(red: 0.00, green: 0.55, blue: 0.52),
            low: Color(red: 0.58, green: 0.31, blue: 0.91))
        case .rose: Shades(
            bright: Color(red: 0.98, green: 0.48, blue: 0.66),
            deep: Color(red: 0.85, green: 0.25, blue: 0.47),
            low: Color(red: 0.75, green: 0.05, blue: 0.20))
        case .green: Shades(
            bright: Color(red: 0.36, green: 0.85, blue: 0.33),
            deep: Color(red: 0.15, green: 0.60, blue: 0.15),
            low: Color(red: 0.98, green: 0.50, blue: 0.10))
        case .blue: Shades(
            bright: Color(red: 0.30, green: 0.62, blue: 1.00),
            deep: Color(red: 0.10, green: 0.40, blue: 0.85),
            low: Color(red: 0.88, green: 0.20, blue: 0.78))
        case .violet: Shades(
            bright: Color(red: 0.69, green: 0.52, blue: 1.00),
            deep: Color(red: 0.50, green: 0.30, blue: 0.88), low: red)
        }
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
}

extension AppStorage where Value == PotionColor {
    /// The Tool's chosen colour preset, saved as a preference, or its default if none
    /// is saved. `store` is for tests.
    init(colorOf tool: Tool, store: UserDefaults? = nil) {
        self.init(wrappedValue: tool.defaultColor, "potionColor.\(tool.cliName)", store: store)
    }
}
