import Foundation
import Testing
@testable import Potions

/// Choosing which Tools to show, in the gear menu: a hidden Tool's CLI isn't run,
/// and the choice is remembered between launches.
@MainActor
struct ToolChoiceTests {
    let clock = TestClock()
    let defaults: UserDefaults

    init() throws {
        defaults = try freshDefaults(for: "ToolChoiceTests")
    }

    func makeStore(_ runner: FakeProcessRunner, isDemoMode: Bool = false) -> ReadingStore {
        ReadingStore(
            isDemoMode: isDemoMode, clock: { clock.now },
            liveSources: [CodexReadingSource(locator: FakeCLILocator(), runner: runner, pause: { _ in })],
            shownTools: SavedShownTools(defaults: defaults)
        )
    }

    func codex() -> FakeProcessRunner {
        FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: 40, windowDurationMins: 300,
                               resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                secondary: nil
            )],
        ])
    }

    @Test func bothToolsAreShownUntilTheUserChooses() {
        let store = makeStore(codex())
        #expect(store.shownTools == [.claude, .codex])
    }

    @Test func turningAToolOffHidesItsPotionsAndStopsItsChecks() async throws {
        let runner = codex()
        let store = makeStore(runner)
        await store.refresh()
        #expect(store.displayModel.potion(.codex, .fiveHour) != nil)

        store.setShown(false, for: .codex)
        #expect(store.displayModel.potion(.codex, .fiveHour) == nil)
        #expect(store.displayModel.menuBarPotions.isEmpty)

        await store.refresh()
        await store.popoverOpened()
        #expect(await runner.launches.count == 1)
        #expect(store.displayModel.potion(.codex, .fiveHour) == nil)
    }

    @Test func aCheckRunningWhenTheToolIsTurnedOffIsDiscarded() async throws {
        let runner = codex()
        await runner.holdNextLaunch()
        let store = makeStore(runner)
        let refreshing = Task { await store.refresh() }
        await runner.waitForLaunches(1)

        store.setShown(false, for: .codex)
        await runner.releaseHeldLaunch()
        await refreshing.value

        #expect(store.displayModel.potion(.codex, .fiveHour) == nil)
        #expect(store.checkProblems[.codex] == nil)
    }

    @Test func withBothOffThePopoverAsksForAToolAndTurningOneOnChecksIt() async throws {
        let runner = codex()
        let store = makeStore(runner)
        store.setShown(false, for: .claude)
        store.setShown(false, for: .codex)

        await store.refresh()
        #expect(store.displayModel.showsSetup)
        #expect(store.shownTools.isEmpty)
        #expect(!store.checkingForFirstReading)
        #expect(await runner.launches.isEmpty)

        store.setShown(true, for: .codex)
        await waitUntil { store.displayModel.potion(.codex, .fiveHour)?.headline == "60% left" }
        #expect(await runner.launches.count == 1)
    }

    @Test func showingAToolAgainChecksItAfresh() async throws {
        let runner = codex()
        let store = makeStore(runner)
        await store.refresh()
        store.setShown(false, for: .codex)

        await runner.holdNextLaunch()
        store.setShown(true, for: .codex)
        await runner.waitForLaunches(2)
        // Its old Reading went when it was hidden, so this is a first check again.
        #expect(store.checkingForFirstReading)
        #expect(store.displayModel.showsSetup)

        await runner.releaseHeldLaunch()
        await waitUntil { store.displayModel.potion(.codex, .fiveHour) != nil }
        #expect(!store.checkingForFirstReading)
    }

    @Test func aHiddenToolHasNoPotionsInDemoMode() {
        let store = makeStore(codex(), isDemoMode: true)
        store.setShown(false, for: .claude)

        #expect(store.displayModel.potion(.claude, .fiveHour) == nil)
        #expect(store.displayModel.potion(.codex, .fiveHour) != nil)
        store.tick()
        #expect(store.displayModel.potion(.claude, .fiveHour) == nil)
    }

    @Test func theChoiceIsRememberedBetweenLaunches() {
        makeStore(codex()).setShown(false, for: .claude)

        let relaunched = makeStore(codex())
        #expect(relaunched.shownTools == [.codex])
    }
}
