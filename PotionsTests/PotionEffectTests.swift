import SwiftUI
import Testing
@testable import Potions

/// The choice of what moves inside the popover's Potions.
struct PotionEffectTests {
    @Test func thereAreThreeEffectsInMenuOrder() {
        #expect(PotionEffect.allCases.map(\.title) == ["Aurora", "Orbs", "Crystal"])
        #expect(Set(PotionEffect.allCases.map(\.shaderIndex)).count == 3)
    }

    @Test func aSavedChoiceIsReadBackAndAMissingOneIsAurora() throws {
        let defaults = try freshDefaults(for: "PotionEffectTests")
        func saved() -> AppStorage<PotionEffect> {
            AppStorage(wrappedValue: .aurora, PotionEffect.preferenceKey, store: defaults)
        }

        #expect(saved().wrappedValue == .aurora)
        saved().wrappedValue = .crystal
        #expect(saved().wrappedValue == .crystal)
    }
}
