import Foundation
import Testing
@testable import Potions

/// Live Codex Potions, seen through the ReadingStore display model. A fake
/// ProcessRunner plays `codex app-server`.
@MainActor
struct LiveCodexTests {
    let clock = TestClock()

    /// Epoch seconds, `seconds` after the test clock's start.
    func epoch(in seconds: TimeInterval) -> Int {
        Int(clock.now.timeIntervalSince1970 + seconds)
    }

    func makeStore(
        _ runner: FakeProcessRunner,
        locator: FakeCLILocator = FakeCLILocator(),
        isDemoMode: Bool = false
    ) -> ReadingStore {
        ReadingStore(isDemoMode: isDemoMode, clock: { clock.now }, liveSources: [
            CodexReadingSource(locator: locator, runner: runner, pause: { _ in }),
        ])
    }

    /// Codex answering with the given Windows straight away.
    func codex(
        fiveHourUsed: Double = 82, sevenDayUsed: Double = 36
    ) -> FakeProcessRunner {
        FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: fiveHourUsed, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                secondary: .init(usedPercent: sevenDayUsed, windowDurationMins: 10080, resetsAt: epoch(in: 200_000))
            )],
        ])
    }

    @Test func showsCodexsLiveLevels() async throws {
        let runner = codex(fiveHourUsed: 82, sevenDayUsed: 36)
        let store = makeStore(runner)

        await store.refresh()

        let fiveHour = try #require(store.displayModel.potion(.codex, .fiveHour))
        #expect(fiveHour.level.percent == 18)
        #expect(fiveHour.level.isLow)
        #expect(fiveHour.nextRefill == clock.now + 3600)
        let sevenDay = try #require(store.displayModel.potion(.codex, .sevenDay))
        #expect(sevenDay.level.percent == 64)
        #expect(sevenDay.nextRefill == clock.now + 200_000)
        #expect(store.displayModel.hiddenTools == [.claude])
        #expect(await runner.launches.map(\.arguments) == [["-s", "read-only", "-a", "never", "app-server"]])
        #expect(await runner.launches.map(\.executable.path) == ["/fake/bin/codex"])
    }

    @Test func windowsAreMatchedByLengthNotBySlot() async throws {
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: 10, windowDurationMins: 10080, resetsAt: epoch(in: 200_000)),
                secondary: .init(usedPercent: 70, windowDurationMins: 300, resetsAt: epoch(in: 3600))
            )],
        ])
        let store = makeStore(runner)

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 30)
        #expect(try #require(store.displayModel.potion(.codex, .sevenDay)).level.percent == 90)
    }

    @Test func anEmptyFirstAnswerIsAskedAgain() async throws {
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [
                CodexReply.empty,
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 25, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                    secondary: nil
                ),
            ],
        ])
        let store = makeStore(runner)

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 75)
        #expect(await runner.launches.count == 1)
    }

    // MARK: - Failed checks keep the previous Reading

    @Test(arguments: [
        CodexReply.empty,
        #"{"result":{"rateLimits":{"primary":{"usedPercent":"lots"}}}}"#,
        #"{"result":{"rateLimits":{"primary":{"usedPercent":5,"windowDurationMins":60,"resetsAt":1}}}}"#,
        "not JSON at all",
        #"{"error":{"code":-32603,"message":"failed to fetch codex rate limits"}}"#,
    ])
    func anUnrecognisedReplyKeepsThePreviousReading(reply: String) async throws {
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 40, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                    secondary: nil
                ),
                reply,
            ],
        ])
        let store = makeStore(runner)
        await store.refresh()

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 60)
        #expect(await runner.launches.count == 2)
    }

    @Test func aTimeoutKeepsThePreviousReading() async throws {
        let runner = codex(fiveHourUsed: 40)
        let store = makeStore(runner)
        await store.refresh()

        await runner.setBehaviour(.timesOut)
        await store.refresh()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 60)
        #expect(await runner.launches.count == 2)
    }

    // MARK: - Hiding Codex

    @Test func codexIsHiddenWhenItIsNotFound() async {
        let runner = codex()
        let store = makeStore(runner, locator: FakeCLILocator(finds: false))

        #expect(store.popoverContent == .setup(.checking))
        await store.refresh()
        #expect(store.popoverContent == .setup(.problems([.codex: .cliMissing])))

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(await runner.launches.isEmpty)
    }

    @Test func aLaterCheckKeepsTheLastProblemUntilItAnswers() async throws {
        let runner = codex(fiveHourUsed: 40)
        await runner.setBehaviour(.timesOut)
        let store = makeStore(runner)
        await store.refresh()
        #expect(store.popoverContent == .setup(.problems([.codex: .failed])))

        await runner.setBehaviour(.answers)
        await runner.holdNextLaunch()
        let second = Task { await store.refresh() }
        await runner.waitForLaunches(2)

        #expect(store.popoverContent == .setup(.problems([.codex: .failed])))

        await runner.releaseHeldLaunch()
        await second.value
        #expect(store.checkProblems[.codex] == nil)
        #expect(store.popoverContent == .potions(store.displayModel))
        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 60)
    }

    @Test func codexIsHiddenWhenItCannotRun() async {
        let runner = codex()
        let store = makeStore(runner)
        await store.refresh()

        await runner.setBehaviour(.cannotStart)
        await store.refresh()

        #expect(store.checkProblems[.codex] == .cannotLaunch)
        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    @Test func codexIsHiddenWhenItIsNotSignedIn() async {
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 40, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                    secondary: nil
                ),
                CodexReply.notSignedIn,
            ],
        ])
        let store = makeStore(runner)
        await store.refresh()

        await store.refresh()

        #expect(store.checkProblems[.codex] == .signedOut)
        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    // MARK: - When checks run

    @Test func overlappingTimerAndPopoverRefreshesStartOnlyOneCheck() async throws {
        let runner = codex(fiveHourUsed: 40)
        await runner.holdNextLaunch()
        let store = makeStore(runner)

        let timer = Task { await store.refresh() }
        await runner.waitForLaunches(1)
        let popover = Task { await store.windowOpened() }
        await letOtherTasksRun()
        await runner.releaseHeldLaunch()
        await timer.value
        await popover.value

        #expect(await runner.launches.count == 1)
        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 60)
    }

    @Test func openingThePopoverChecksAtMostOnceAMinute() async {
        let runner = codex()
        let store = makeStore(runner)

        await store.windowOpened()
        clock.advance(by: 59)
        await store.windowOpened()
        #expect(await runner.launches.count == 1)

        clock.advance(by: 1)
        await store.windowOpened()
        #expect(await runner.launches.count == 2)
    }

    @Test func checksPauseInDemoMode() async {
        let runner = codex()
        let store = makeStore(runner, isDemoMode: true)

        await store.refresh()
        await store.windowOpened()

        #expect(await runner.launches.isEmpty)
    }

    @Test func aSlowReplyAfterSwitchingIntoDemoModeIsDiscarded() async throws {
        let runner = codex(fiveHourUsed: 40)
        await runner.holdNextLaunch()
        let store = makeStore(runner)
        let refreshing = Task { await store.refresh() }
        await runner.waitForLaunches(1)

        store.isDemoMode = true
        await runner.releaseHeldLaunch()
        await refreshing.value

        // Demo mode's Codex 5h Potion starts 74% used, not the live 40%.
        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 26)
    }

    @Test func switchingDemoModeOffChecksAtOnceAndDiscardsTheEarlierCheck() async throws {
        let runner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 10, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                    secondary: nil
                ),
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 40, windowDurationMins: 300, resetsAt: epoch(in: 3600)),
                    secondary: nil
                ),
            ],
        ])
        await runner.holdNextLaunch()
        let store = makeStore(runner)
        let slowCheck = Task { await store.refresh() }
        await runner.waitForLaunches(1)

        store.isDemoMode = true
        store.isDemoMode = false
        // The new check answers first, with the first reply: 10% used.
        await waitUntil { store.displayModel.potion(.codex, .fiveHour) != nil }
        await runner.releaseHeldLaunch()
        await slowCheck.value

        // The slow check's reply, 40% used, is discarded.
        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 90)
        #expect(await runner.launches.count == 2)
    }
}
