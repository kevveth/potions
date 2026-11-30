import Foundation
import Testing
@testable import Potions

/// The floating window "Keep on screen" opens: at most one, and it reopens at launch
/// only if it was open when the app quit.
@MainActor
struct FloatingWindowTests {
    let defaults: UserDefaults

    init() throws {
        // One suite per test, since tests run in parallel.
        let suite = "FloatingWindowTests-\(UUID().uuidString)"
        defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func showingTwiceKeepsOneWindowOpen() {
        let window = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        let store = ReadingStore(isDemoMode: true)

        window.show(store: store)
        let first = window.panel
        window.show(store: store)

        #expect(window.isOpen)
        #expect(window.panel === first)
        window.close()
    }

    @Test func itReopensAtLaunchOnlyIfItWasOpen() {
        let store = ReadingStore(isDemoMode: true)
        let first = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        first.restore(store: store)
        #expect(!first.isOpen)

        first.show(store: store)
        // Quitting leaves it marked open, so the next launch reopens it.
        let relaunched = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        relaunched.restore(store: store)
        #expect(relaunched.isOpen)

        relaunched.close()
        first.close()
        let afterClosing = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        afterClosing.restore(store: store)
        #expect(!afterClosing.isOpen)
    }
}
