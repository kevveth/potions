import SwiftUI

/// Draws one popover Potion: a low-poly glass bottle in 3D, with liquid up to its Level
/// and light moving inside it. All popover Potion drawing stays behind this view. Its
/// frame is the bottle's; the stopper, shadow and glow reach outside it.
///
/// When the Level falls, the liquid springs to its new height. When it rises, it pours
/// back in: usage within a Window only grows, so a Level rises only when its Window has
/// refilled. An empty Potion's stopper pops off, and returns after the Refill.
struct PotionView: View {
    /// The Level to show.
    var level: Level
    /// The Tool's colour preset. Low changes it.
    var color: PotionColor
    /// What moves inside the liquid.
    var effect = PotionEffect.aurora
    /// Drains the colour, because the Reading may no longer be right.
    var isStale = false
    /// The Potion moves only while this is true; otherwise one still frame is drawn.
    var isAnimated = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let renderer = PotionRenderer.shared {
            GeometryReader { proxy in
                let side = proxy.size.height / PotionCanvas.bottle.height
                let height = side * PotionCanvas.heightRatio
                PotionCanvas(renderer: renderer, look: PotionCanvas.Look(
                    level: level, color: color, effect: effect, isStale: isStale,
                    isAnimated: isAnimated && !reduceMotion
                ))
                .frame(width: side, height: height)
                .position(
                    x: proxy.size.width / 2,
                    y: proxy.size.height + side * PotionCanvas.bottle.minY - height / 2
                )
            }
        } else {
            FlatPotionView(
                level: level, liquid: color.liquid(isLow: level.isLow), glass: .secondary,
                lineWidth: 2, isStale: isStale
            )
        }
    }
}

// MARK: - Previews

/// A popover-sized, animated Potion for previews.
private struct PotionPreview: View {
    var level: Level
    var effect = PotionEffect.aurora
    var isStale = false

    var body: some View {
        PotionView(
            level: level, color: Tool.claude.defaultColor, effect: effect,
            isStale: isStale, isAnimated: true
        )
        .frame(width: 76, height: 100)
        .padding(30)
    }
}

#Preview("Aurora") { PotionPreview(level: .full) }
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
