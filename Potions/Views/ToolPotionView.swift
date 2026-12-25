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
    /// Whether a drag carries the whole window, instead of tilting this Potion.
    var dragMovesWindow = false
    @AppStorage private var color: PotionColor
    @AppStorage private var effect: PotionEffect

    /// Reads the Tool's colour and the style's effect from the preferences.
    init(potion: PotionDisplay, style: PotionStyle, isAnimated: Bool, dragMovesWindow: Bool = false) {
        self.potion = potion
        self.style = style
        self.isAnimated = isAnimated
        self.dragMovesWindow = dragMovesWindow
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
            dragMovesWindow: dragMovesWindow
        )
        .accessibilityElement()
        .accessibilityLabel(potion.spokenLabel)
        .accessibilityValue(potion.spokenValue)
    }
}
