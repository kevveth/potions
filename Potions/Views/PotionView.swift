import SwiftUI

/// Draws one popover Potion: a glass bottle in 3D, with liquid up to its Level and light
/// moving inside it. All popover Potion drawing stays behind this view. Its frame's height
/// sets the scale, at which a 5h bottle fills it and a 7d one is a little smaller; the
/// shadow and glow reach outside it, and so does a stopper on the ground.
///
/// When the Level falls, the liquid springs to its new height. When it rises, it pours
/// back in: usage within a Window only grows, so a Level rises only when its Window has
/// refilled. An empty Potion's stopper pops off, and returns after the Refill.
struct PotionView: View {
    /// The Level to show.
    var level: Level
    /// The Potion's Window, which has its own bottle.
    var window = Window.fiveHour
    /// The Tool's colour preset. Low changes it.
    var color: PotionColor
    /// How the bottle looks.
    var style = PotionStyle.standard
    /// What moves inside the liquid. Nil is the style's default.
    var effect: PotionEffect?
    /// Drains the colour, because the Reading may no longer be right.
    var isStale = false
    /// The Potion moves only while this is true; otherwise one still frame is drawn.
    var isAnimated = false
    /// Whether it's in the floating window, where a drag carries the whole window and the
    /// Potion rests while the pointer is away.
    var isFloating = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let renderer = PotionRenderer.shared {
            GeometryReader { proxy in
                let side = proxy.size.height / PotionCanvas.bottle.height
                let height = side * PotionCanvas.heightRatio
                PotionCanvas(renderer: renderer, look: PotionCanvas.Look(
                    shape: PotionShape(style: style, window: window), level: level, color: color,
                    effect: effect ?? style.effects[0], isStale: isStale,
                    isAnimated: isAnimated && !reduceMotion, isFloating: isFloating
                ))
                .frame(width: side, height: height)
                .position(
                    x: proxy.size.width / 2,
                    y: proxy.size.height + side * PotionCanvas.bottle.minY - height / 2
                )
            }
        } else {
            FlatPotionView(
                level: level, color: color.liquid(isLow: level.isLow), emptyColor: .secondary,
                style: style, isStale: isStale
            )
        }
    }
}

// MARK: - Previews

/// A popover-sized, animated Potion for previews.
private struct PotionPreview: View {
    var level: Level
    var window = Window.fiveHour
    var style = PotionStyle.standard
    var effect: PotionEffect?
    var isStale = false

    var body: some View {
        PotionView(
            level: level, window: window, color: Tool.claude.defaultColor, style: style,
            effect: effect, isStale: isStale, isAnimated: true
        )
        .frame(width: 76, height: 100)
        .padding(30)
    }
}

#Preview("Smooth") { PotionPreview(level: .full, style: .smooth) }
#Preview("Smooth 7d") { PotionPreview(level: .full, window: .sevenDay, style: .smooth) }
#Preview("Low poly") { PotionPreview(level: .full, style: .lowPoly) }
#Preview("Low poly 7d") { PotionPreview(level: .full, window: .sevenDay, style: .lowPoly) }
#Preview("Orbs") { PotionPreview(level: .full, effect: .orbs) }
#Preview("Crystal") { PotionPreview(level: .full, effect: .crystal) }
#Preview("Low") { PotionPreview(level: Level(percent: 12)) }
#Preview("Stale") { PotionPreview(level: Level(percent: 60), isStale: true) }
#Preview("Empty") { PotionPreview(level: .empty) }

/// Buttons to watch the spring (Use 25%), the stopper (at 0%) and the pour (Refill).
private struct LevelChangesPreview: View {
    @State private var percent = 70.0

    var body: some View {
        VStack {
            PotionPreview(level: Level(percent: percent))
            HStack {
                Button("Use 25%") { percent = max(percent - 25, 0) }
                Button("Refill") { percent = 100 }
            }
        }
        .padding()
    }
}

#Preview("Level changes") { LevelChangesPreview() }
