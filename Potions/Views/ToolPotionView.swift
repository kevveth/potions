import SwiftUI

/// One Potion in its Tool's chosen colour and its style's chosen effect, which VoiceOver
/// can read. The popover and the floating window both use it, so they always match.
///
/// Each style has its own saved effect, read when the view is made, so give it the style
/// as its `id`.
struct ToolPotionView: View {
    /// What to show.
    let potion: PotionDisplay
    /// How the bottle looks.
    let style: PotionStyle
    /// Whether the Potion moves.
    let isAnimated: Bool
    /// Whether it's in the floating window, where a drag carries the whole window and the
    /// Potion rests while the pointer is away.
    var isFloating = false
    @AppStorage private var color: PotionColor
    @AppStorage private var effect: PotionEffect

    /// Reads the Tool's colour and the style's effect from the preferences.
    init(potion: PotionDisplay, style: PotionStyle, isAnimated: Bool, isFloating: Bool = false) {
        self.potion = potion
        self.style = style
        self.isAnimated = isAnimated
        self.isFloating = isFloating
        _color = AppStorage(colorOf: potion.tool)
        _effect = AppStorage(effectOf: style)
    }

    var body: some View {
        PotionView(
            level: potion.level,
            window: potion.window,
            color: color,
            style: style,
            effect: effect,
            isStale: potion.isStale,
            isAnimated: isAnimated,
            isFloating: isFloating
        )
        .accessibilityElement()
        .accessibilityLabel(potion.spokenLabel)
        .accessibilityValue(potion.spokenValue)
    }
}
