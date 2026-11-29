import SwiftUI
import Testing
@testable import Potions

@MainActor
struct PopoverRetryTests {
    @Test func retryShowsAPotionAfterAnInitialFailure() async throws {
        let clock = TestClock()
        let runner = FakeProcessRunner(.timesOut, replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: 30, windowDurationMins: 300,
                               resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                secondary: nil
            )],
        ])
        let store = ReadingStore(isDemoMode: false, clock: { clock.now }, liveSources: [
            CodexReadingSource(locator: FakeCLILocator(), runner: runner, pause: { _ in }),
        ])
        await store.popoverOpened()
        #expect(store.checkProblems == [.codex: .failed])
        #expect(store.displayModel.showsSetup)

        let host = NSHostingView(rootView: PopoverView(store: store))
        let window = NSWindow(contentRect: .zero, styleMask: .titled, backing: .buffered, defer: false)
        window.contentView = host
        window.setContentSize(host.fittingSize)
        host.layoutSubtreeIfNeeded()
        let retry = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: "r",
            charactersIgnoringModifiers: "r", isARepeat: false, keyCode: 15
        ))
        await runner.setBehaviour(.answers)
        try #require(host.performKeyEquivalent(with: retry))
        await waitUntil { store.displayModel.potion(.codex, .fiveHour)?.headline == "70% left" }
        #expect(await runner.launches.count == 2)
    }
}
