import SwiftUI
import Testing
@testable import Potions

/// The choice of bottle, and of what moves inside it.
struct PotionStyleTests {
    @Test func eachStyleOffersItsOwnEffectsInMenuOrder() {
        #expect(PotionStyle.allCases.map(\.title) == ["Smooth", "Low poly"])
        #expect(PotionStyle.smooth.effects.map(\.title) == ["Bubbles", "Aurora", "Orbs"])
        #expect(PotionStyle.lowPoly.effects.map(\.title) == ["Aurora", "Orbs", "Crystal"])
        #expect(Set(PotionEffect.allCases.map(\.shaderIndex)).count == PotionEffect.allCases.count)
    }

    @Test func aSavedStyleIsReadBackAndAMissingOneIsLowPoly() throws {
        let defaults = try freshDefaults(for: "PotionStyleTests.style")
        func saved() -> AppStorage<PotionStyle> {
            AppStorage(wrappedValue: .standard, PotionStyle.preferenceKey, store: defaults)
        }

        #expect(saved().wrappedValue == .lowPoly)
        saved().wrappedValue = .smooth
        #expect(saved().wrappedValue == .smooth)
    }

    @Test func eachStyleRemembersItsOwnEffect() throws {
        let defaults = try freshDefaults(for: "PotionStyleTests.effect")
        func saved(_ style: PotionStyle) -> PotionEffect {
            AppStorage(effectOf: style, store: defaults).wrappedValue
        }

        #expect(saved(.smooth) == .bubbles)
        #expect(saved(.lowPoly) == .aurora)
        AppStorage(effectOf: .lowPoly, store: defaults).wrappedValue = .crystal
        #expect(saved(.smooth) == .bubbles)
        #expect(saved(.lowPoly) == .crystal)
    }
}
