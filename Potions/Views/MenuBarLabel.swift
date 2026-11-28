import SwiftUI

/// The menu-bar item: the two tiny 5h Potions.
struct MenuBarLabel: View {
    let store: ReadingStore

    var body: some View {
        MenuBarImage(potions: store.displayModel.menuBarPotions)
    }
}

/// A menu-bar label only shows simple content such as an image, and template images
/// lose their colour. So the Potions are drawn into a non-template image. SwiftUI
/// runs `body` again only when `potions` changes, which is when it would look
/// different.
private struct MenuBarImage: View {
    let potions: [MenuBarPotion]

    var body: some View {
        Image(nsImage: render())
            .accessibilityLabel(accessibilityText)
    }

    private var accessibilityText: String {
        guard !potions.isEmpty else { return "Potions: no Readings" }
        return potions
            .map { "\($0.tool.name) 5h \(Int($0.level.rounded(.down)))%" }
            .joined(separator: ", ")
    }

    private func render() -> NSImage {
        // One mid grey for the glass: the image can't adapt to the menu bar, which
        // may be light or dark whatever the system appearance is.
        let glass = Color(white: 0.55)
        let content = HStack(spacing: 4) {
            if potions.isEmpty {
                PotionView(level: 0, liquid: .clear, glass: glass, lineWidth: 1)
                    .frame(width: 13, height: 17)
            }
            ForEach(potions, id: \.tool) { potion in
                PotionView(
                    level: potion.level,
                    liquid: potion.tool.liquidColor(isLow: potion.isLow),
                    glass: glass,
                    lineWidth: 1
                )
                .frame(width: 13, height: 17)
            }
        }
        // Room for the outline, which is drawn half outside the bottle.
        .padding(.horizontal, 1)
        .padding(.vertical, 0.5)

        let renderer = ImageRenderer(content: content)
        renderer.scale = NSScreen.screens.map(\.backingScaleFactor).max() ?? 2
        let image = renderer.nsImage ?? NSImage()
        image.isTemplate = false
        return image
    }
}
