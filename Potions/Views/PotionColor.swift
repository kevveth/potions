import AppKit
import SwiftUI

/// A colour preset for a Tool's Potions, chosen in the gear menu's Colours submenu.
/// Low is the same red for every preset, so it always looks the same. The raw value is
/// what's saved as the preference.
enum PotionColor: String, CaseIterable {
    case amber, teal, rose, green, blue, violet

    /// As the Colours submenu shows it.
    var title: String { rawValue.capitalized }

    /// The liquid's colour in the menu bar and the swatches. The popover's Potions use
    /// `palette`. On a light menu bar the usual colour is deeper, so it
    /// doesn't wash out. Each bright colour is about as bright as the amber, so every
    /// preset reads equally well when tiny.
    func liquid(isLow: Bool, onLightBar: Bool = false) -> Color {
        if isLow { return Self.low }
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

    private static let low = Color(red: 0.91, green: 0.18, blue: 0.15)

    /// A preset's two colours: usual, and usual on a light menu bar.
    private struct Shades {
        var bright: Color
        var deep: Color
    }

    private var shades: Shades {
        switch self {
        case .amber: Shades(
            bright: Color(red: 0.98, green: 0.67, blue: 0.08),
            deep: Color(red: 0.85, green: 0.50, blue: 0.00))
        case .teal: Shades(
            bright: Color(red: 0.10, green: 0.82, blue: 0.76),
            deep: Color(red: 0.00, green: 0.55, blue: 0.52))
        case .rose: Shades(
            bright: Color(red: 0.98, green: 0.48, blue: 0.66),
            deep: Color(red: 0.85, green: 0.25, blue: 0.47))
        case .green: Shades(
            bright: Color(red: 0.08, green: 0.85, blue: 0.56),
            deep: Color(red: 0.02, green: 0.57, blue: 0.37))
        case .blue: Shades(
            bright: Color(red: 0.30, green: 0.62, blue: 1.00),
            deep: Color(red: 0.10, green: 0.40, blue: 0.85))
        case .violet: Shades(
            bright: Color(red: 0.69, green: 0.52, blue: 1.00),
            deep: Color(red: 0.50, green: 0.30, blue: 0.88))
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
