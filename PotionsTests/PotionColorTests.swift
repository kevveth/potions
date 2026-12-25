import SwiftUI
import Testing
@testable import Potions

/// The colour presets a Tool's Potions can be drawn in, and the one they share when Low.
struct PotionColorTests {
    @Test func theDefaultsAreAmberForClaudeAndGreenForCodex() {
        #expect(Tool.claude.defaultColor == .amber)
        #expect(Tool.codex.defaultColor == .green)
    }

    @Test func thereAreSixPresetsInMenuOrder() {
        #expect(PotionColor.allCases == [.amber, .teal, .rose, .green, .blue, .violet])
    }

    @Test func lowIsTheSameRedForEveryPreset() {
        let red = Color(red: 0.91, green: 0.18, blue: 0.15)
        for preset in PotionColor.allCases {
            #expect(preset.liquid(isLow: true) == red, "\(preset)")
            #expect(preset.liquid(isLow: true, onLightBar: true) == red, "\(preset)")
            #expect(preset.liquid(isLow: false) != red, "\(preset)")
        }
    }

    @Test(arguments: PotionStyle.allCases)
    func everyPresetHasItsOwnPopoverPalette(style: PotionStyle) {
        let palettes = PotionColor.allCases.map { $0.palette(style) } + [.low(style)]
        #expect(Set(palettes.map(\.colors)).count == palettes.count)
        // As many as the style's shader reads.
        #expect(palettes.allSatisfy { $0.colors.count == (style == .smooth ? 4 : 8) })
    }

    @Test func eachPresetIsDeeperOnALightMenuBar() {
        for preset in PotionColor.allCases {
            #expect(
                preset.liquid(isLow: false, onLightBar: true) != preset.liquid(isLow: false),
                "\(preset)"
            )
        }
    }

    @Test func aSavedChoiceIsReadBackAndAMissingOneIsTheDefault() throws {
        let defaults = try freshDefaults(for: "PotionColorTests")
        let codex = AppStorage(colorOf: .codex, store: defaults)

        #expect(codex.wrappedValue == .green)
        codex.wrappedValue = .rose
        #expect(AppStorage(colorOf: .codex, store: defaults).wrappedValue == .rose)
        #expect(AppStorage(colorOf: .claude, store: defaults).wrappedValue == .amber)
    }
}
