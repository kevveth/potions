import AppKit
import Testing
@testable import Potions

/// How often `start()` checks and recomputes the display model, with the sleeps
/// between steps released by hand.
@MainActor
struct DisplayCadenceTests {
    let clock = TestClock()
    let sleeps = FakeSleep()
    let wakeNotifications = NotificationCenter()

    func makeStore(isDemoMode: Bool = false) -> ReadingStore {
        ReadingStore(isDemoMode: isDemoMode, clock: { clock.now }, sleep: { [sleeps] in
            try await sleeps.sleep($0)
        })
    }

    func reading(_ tool: Tool, fiveHourUsed: Double = 90, refillsIn: TimeInterval = 3600) -> Reading {
        Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: fiveHourUsed, resetsAt: clock.now + refillsIn),
            .sevenDay: WindowReading(percentUsed: 10, resetsAt: clock.now + 2 * 86_400),
        ], takenAt: clock.now)
    }

    @Test func liveModeRecomputesEveryMinuteWithoutANewReading() async throws {
        let store = makeStore()
        store.receive(reading(.claude))
        store.start(wakeNotifications: wakeNotifications)
        await sleeps.waitForPending([.seconds(60), .seconds(300)])
        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level != .full)

        clock.advance(by: 2 * 3600)
        await sleeps.release(.seconds(60))
        await sleeps.waitForPending([.seconds(60), .seconds(300)])

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(potion.level == .full)
        #expect(potion.isStale)
    }

    @Test func demoModeRecomputesEveryTwoSecondsAndTheLevelsMove() async {
        let store = makeStore(isDemoMode: true)
        store.start(wakeNotifications: wakeNotifications)
        await sleeps.waitForPending([.seconds(2), .seconds(300)])

        for _ in 0..<5 {
            let before = store.displayModel.potions.map(\.level)
            clock.advance(by: 2)
            await sleeps.release(.seconds(2))
            await sleeps.waitForPending([.seconds(2), .seconds(300)])
            #expect(store.displayModel.potions.map(\.level) != before)
        }
    }

    @Test func switchingDemoModeRestartsTheDisplayLoopAtOnce() async {
        let store = makeStore()
        store.start(wakeNotifications: wakeNotifications)
        await sleeps.waitForPending([.seconds(60), .seconds(300)])

        store.isDemoMode = true
        await sleeps.waitForPending([.seconds(2), .seconds(300)])

        store.isDemoMode = false
        await sleeps.waitForPending([.seconds(60), .seconds(300)])
    }

    @Test func nothingLoopsUntilStartIsCalled() async {
        let store = makeStore()
        store.isDemoMode = true
        store.isDemoMode = false
        for _ in 0..<100 { await Task.yield() }

        await sleeps.waitForPending([])
    }

    @Test func theRefreshLoopChecksEveryFiveMinutes() async {
        let store = makeStore()
        store.start(wakeNotifications: wakeNotifications)
        await sleeps.waitForPending([.seconds(60), .seconds(300)])

        await sleeps.release(.seconds(300))
        await sleeps.waitForPending([.seconds(60), .seconds(300)])
    }

    @Test func wakingTheMacShowsRefillAndStaleWithoutANewReading() async throws {
        let store = makeStore()
        store.start(wakeNotifications: wakeNotifications)
        store.receive(reading(.claude))

        // Asleep for two hours: nothing recomputes the display meanwhile.
        clock.advance(by: 2 * 3600)
        let beforeWake = try #require(store.displayModel.potion(.claude, .fiveHour))
        wakeNotifications.post(name: NSWorkspace.didWakeNotification, object: nil)

        let afterWake = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(!beforeWake.isStale)
        #expect(afterWake.isStale)
        #expect(afterWake.level == .full)
        #expect(afterWake.staleText == "as of 2h 0m ago")
    }
}
