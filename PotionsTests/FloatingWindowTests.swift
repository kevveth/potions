import AppKit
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

    @Test func itNeverTakesTheKeyboard() throws {
        let window = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        defer { window.close() }
        window.show(store: ReadingStore(isDemoMode: true))
        let panel = try #require(window.panel)
        #expect(!panel.canBecomeKey)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
    }

    @Test func itResizesAroundThePotionsThatAreShown() async throws {
        let store = ReadingStore(isDemoMode: true)
        let window = FloatingPotionsWindow(defaults: defaults, frameName: nil)
        defer { window.close() }
        window.show(store: store)
        let panel = try #require(window.panel)
        await letOtherTasksRun()
        let both = panel.frame
        #expect(both.width > 200)

        store.setShown(false, for: .codex)
        await waitUntil { panel.frame.width < both.width }
        #expect(abs(panel.frame.midX - both.midX) <= 1)
        #expect(panel.frame.minY == both.minY)
    }

    @Test func aGrowingWindowStaysOnTheScreenItWasOn() {
        let screen = NSRect(x: 0, y: 0, width: 1000, height: 800)
        let corner = NSRect(x: 850, y: 0, width: 150, height: 100)
        let size = CGSize(width: 300, height: 120)
        let grown = FloatingPotionsWindow.frame(fitting: size, from: corner, on: screen)
        #expect(grown == NSRect(x: 700, y: 0, width: 300, height: 120))

        // Left partly off screen on purpose, it isn't pulled back.
        let halfOff = corner.offsetBy(dx: 100, dy: 0)
        let kept = FloatingPotionsWindow.frame(fitting: size, from: halfOff, on: screen)
        #expect(kept.midX == halfOff.midX)
    }
}
