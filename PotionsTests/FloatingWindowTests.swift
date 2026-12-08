import Foundation
import Testing
@testable import Potions

/// The floating window opens at most once, can restore at launch, and requests
/// a Reading when it opens.
@MainActor
struct FloatingWindowTests {
    let defaults: UserDefaults

    init() throws {
        defaults = try freshDefaults(for: "FloatingWindowTests")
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

    @Test func openingOrReopeningRequestsAReadingAndSharesThePopoverThrottle() async {
        let clock = TestClock()
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: 40, windowDurationMins: 300,
                               resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                secondary: nil
            )],
        ])
        let store = ReadingStore(isDemoMode: false, clock: { clock.now }, liveSources: [
            CodexReadingSource(locator: FakeCLILocator(), runner: runner, pause: { _ in }),
        ])
        let window = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        defer { window.close() }

        window.show(store: store)
        await waitUntil { store.displayModel.potion(.codex, .fiveHour) != nil }
        #expect(await runner.launches.count == 1)

        clock.advance(by: 59)
        await store.windowOpened()
        #expect(await runner.launches.count == 1)

        clock.advance(by: 1)
        window.show(store: store)
        await letOtherTasksRun()
        #expect(await runner.launches.count == 1)

        window.close()
        window.show(store: store)
        await runner.waitForLaunches(2)
        #expect(await runner.launches.count == 2)
    }
}
