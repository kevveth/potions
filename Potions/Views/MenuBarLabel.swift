import SwiftUI

/// The menu-bar item: one tiny Potion for each Tool with a 5h Reading.
struct MenuBarLabel: View {
    let store: ReadingStore
    // One per Tool: AppStorage can't be made in a loop.
    @AppStorage(colorOf: .claude) private var claudeColor
    @AppStorage(colorOf: .codex) private var codexColor
    @AppStorage(PotionStyle.preferenceKey) private var style = PotionStyle.standard

    var body: some View {
        MenuBarImage(
            potions: store.displayModel.menuBarPotions,
            colors: [.claude: claudeColor, .codex: codexColor],
            style: style,
            spokenText: store.displayModel.menuBarSpokenText
        )
    }
}

/// A menu-bar label only shows simple content such as an image, and template images
/// lose their colour. So the Potions are drawn into a non-template image. SwiftUI
/// can skip running `body` while `potions` is unchanged, but doesn't promise to.
/// In Demo mode the Levels change on every tick anyway. The Potions are flat
/// and still: the 3D ones, their effects and their movement are for the popover only.
private struct MenuBarImage: View {
    let potions: [MenuBarPotion]
    /// Each Tool's chosen colour preset.
    let colors: [Tool: PotionColor]
    /// How the bottles look.
    let style: PotionStyle
    let spokenText: String
    /// In points. As large as fits the shortest macOS menu bar with room to spare.
    private let potionSize = CGSize(width: 16, height: 20)
    private let lineWidth: CGFloat = 1.5

    var body: some View {
        Image(nsImage: render())
            .accessibilityLabel(spokenText)
    }

    /// The menu bar can be light or dark whatever the system appearance is (it
    /// follows the wallpaper), and a non-template image isn't recoloured for it. So
    /// both versions are drawn up front, and the image picks one each time macOS
    /// draws it.
    private func render() -> NSImage {
        let scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        guard let onLightBar = draw(onLightBar: true, scale: scale),
              let onDarkBar = draw(onLightBar: false, scale: scale)
        else { return NSImage() }

        let size = NSSize(
            width: CGFloat(onDarkBar.width) / scale,
            height: CGFloat(onDarkBar.height) / scale
        )
        let image = NSImage(size: size, flipped: false) { rect in
            let appearance = NSAppearance.currentDrawing()
            let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            NSGraphicsContext.current?.cgContext.draw(
                isDark ? onDarkBar : onLightBar, in: rect
            )
            return true
        }
        image.isTemplate = false
        return image
    }

    private func draw(onLightBar: Bool, scale: CGFloat) -> CGImage? {
        // Nearly as strong as the menu bar's own icons.
        let glass = Color(white: onLightBar ? 0.2 : 0.9)
        let content = HStack(spacing: 4) {
            if potions.isEmpty {
                FlatPotionView(
                    level: .empty, liquid: .clear, glass: glass, lineWidth: lineWidth, style: style
                )
                .frame(width: potionSize.width, height: potionSize.height)
            }
            ForEach(potions, id: \.tool) { potion in
                FlatPotionView(
                    level: potion.level,
                    liquid: (colors[potion.tool] ?? potion.tool.defaultColor).liquid(
                        isLow: potion.level.isLow, onLightBar: onLightBar
                    ),
                    glass: glass,
                    lineWidth: lineWidth,
                    style: style,
                    isStale: potion.isStale
                )
                .frame(width: potionSize.width, height: potionSize.height)
            }
        }
        // Room for the outline, which is drawn half outside the bottle.
        .padding(.horizontal, 1)
        .padding(.vertical, 0.75)

        let renderer = ImageRenderer(content: content)
        renderer.scale = scale
        return renderer.cgImage
    }
}
