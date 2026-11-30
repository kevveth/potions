import SwiftUI
import Testing
@testable import Potions

/// The colour presets a Tool's Potions can be drawn in, and each one's Low colour.
struct PotionColorTests {
    @Test func theDefaultsAreAmberForClaudeAndTealForCodex() {
        #expect(Tool.claude.defaultColor == .amber)
        #expect(Tool.codex.defaultColor == .teal)
    }

    @Test func thereAreSixPresetsInMenuOrder() {
        #expect(PotionColor.allCases == [.amber, .teal, .rose, .green, .blue, .violet])
    }

    @Test func eachPresetHasItsOwnLowColour() {
        for preset in PotionColor.allCases {
            #expect(preset.liquid(isLow: true) != preset.liquid(isLow: false), "\(preset)")
            #expect(
                preset.liquid(isLow: true, onLightBar: true) == preset.liquid(isLow: true),
                "\(preset): Low reads the same on any menu bar"
            )
        }
    }

    @Test func eachPresetIsDeeperOnALightMenuBar() {
        for preset in PotionColor.allCases {
            #expect(
                preset.liquid(isLow: false, onLightBar: true) != preset.liquid(isLow: false),
                "\(preset)"
            )
        }
    }

    @Test func amberAndVioletTurnRedAndTheOtherLowColoursDiffer() {
        let red = Color(red: 0.91, green: 0.18, blue: 0.15)
        #expect(PotionColor.amber.liquid(isLow: true) == red)
        #expect(PotionColor.violet.liquid(isLow: true) == red)
        let others = [PotionColor.teal, .rose, .green, .blue].map { $0.liquid(isLow: true) }
        #expect(Set(others.map(\.description)).count == 4)
        #expect(!others.contains(red))
    }

    @Test func amberAndTealKeepTheOriginalColours() {
        #expect(PotionColor.amber.liquid(isLow: false) == Color(red: 0.98, green: 0.67, blue: 0.08))
        #expect(PotionColor.amber.liquid(isLow: false, onLightBar: true) == Color(red: 0.85, green: 0.50, blue: 0.00))
        #expect(PotionColor.amber.liquid(isLow: true) == Color(red: 0.91, green: 0.18, blue: 0.15))
        #expect(PotionColor.teal.liquid(isLow: false) == Color(red: 0.10, green: 0.82, blue: 0.76))
        #expect(PotionColor.teal.liquid(isLow: false, onLightBar: true) == Color(red: 0.00, green: 0.55, blue: 0.52))
        #expect(PotionColor.teal.liquid(isLow: true) == Color(red: 0.58, green: 0.31, blue: 0.91))
    }

    @Test func aSavedChoiceIsReadBackAndAMissingOneIsTheDefault() throws {
        let defaults = try #require(UserDefaults(suiteName: "PotionColorTests"))
        defaults.removePersistentDomain(forName: "PotionColorTests")
        let codex = AppStorage(colorOf: .codex, store: defaults)

        #expect(codex.wrappedValue == .teal)
        codex.wrappedValue = .rose
        #expect(AppStorage(colorOf: .codex, store: defaults).wrappedValue == .rose)
        #expect(AppStorage(colorOf: .claude, store: defaults).wrappedValue == .amber)
    }
}
