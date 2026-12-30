import Foundation
import Testing
@testable import Potions

/// A clock the test moves by hand.
@MainActor
final class TestClock {
    var now = Date(timeIntervalSince1970: 1_000_000)

    func advance(by seconds: TimeInterval) {
        now += seconds
    }
}

@MainActor
struct ReadingStoreTests {
    let clock = TestClock()

    func makeStore() -> ReadingStore {
        ReadingStore(isDemoMode: false, clock: { clock.now })
    }

    /// A synthetic Reading whose Windows reset in the future.
    func reading(
        _ tool: Tool,
        fiveHourUsed: Double = 40,
        sevenDayUsed: Double = 10,
        fiveHourRefillsIn: TimeInterval = 3600,
        sevenDayRefillsIn: TimeInterval = 86_400
    ) -> Reading {
        Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: fiveHourUsed, resetsAt: clock.now + fiveHourRefillsIn),
            .sevenDay: WindowReading(percentUsed: sevenDayUsed, resetsAt: clock.now + sevenDayRefillsIn),
        ], takenAt: clock.now)
    }

    @Test func levelIsWhatIsLeftOfEachWindow() throws {
        let store = makeStore()

        store.receive(reading(.claude, fiveHourUsed: 40, sevenDayUsed: 10))

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 60)
        #expect(try #require(store.displayModel.potion(.claude, .sevenDay)).level.percent == 90)
    }

    @Test(arguments: [(-5.0, 100.0), (0, 100), (100, 0), (130, 0)])
    func levelStaysBetweenEmptyAndFull(percentUsed: Double, level: Double) throws {
        let store = makeStore()

        store.receive(reading(.codex, fiveHourUsed: percentUsed))

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == level)
    }

    @Test(arguments: [(79.0, false), (80, false), (80.5, true), (81, true), (100, true)])
    func potionIsLowOnlyBelowALevelOf20(percentUsed: Double, isLow: Bool) throws {
        let store = makeStore()

        store.receive(reading(.claude, fiveHourUsed: percentUsed))

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.isLow == isLow)
    }

    @Test func sevenDayPotionsFollowTheSameLowRule() throws {
        let store = makeStore()

        store.receive(reading(.codex, sevenDayUsed: 81))

        #expect(try #require(store.displayModel.potion(.codex, .sevenDay)).level.isLow)
    }

    @Test func potionShowsWhenItsWindowRefills() throws {
        let store = makeStore()
        let received = clock.now

        store.receive(reading(.claude, fiveHourRefillsIn: 3600))
        clock.advance(by: 600)
        store.tick()

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(potion.nextRefill == received + 3600)
    }

    @Test(arguments: [3600.0, 3601, 90_000])
    func potionRefillsOnceTheResetTimePasses(elapsed: TimeInterval) throws {
        let store = makeStore()
        store.receive(reading(.claude, fiveHourUsed: 95, sevenDayUsed: 50,
                              fiveHourRefillsIn: 3600, sevenDayRefillsIn: 200_000))

        clock.advance(by: elapsed)
        store.tick()

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(potion.level == .full)
        #expect(!potion.level.isLow)
        #expect(potion.nextRefill == nil)
        #expect(potion.refillText == "full")
        // The other Window has not reset, so it keeps its Level.
        #expect(try #require(store.displayModel.potion(.claude, .sevenDay)).level.percent == 50)
    }

    @Test func aNewReadingAfterRefillReplacesTheFullLevel() throws {
        let store = makeStore()
        store.receive(reading(.claude, fiveHourUsed: 95, fiveHourRefillsIn: 60))
        clock.advance(by: 120)
        store.tick()

        store.receive(reading(.claude, fiveHourUsed: 30))

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(potion.level.percent == 70)
        #expect(potion.nextRefill == clock.now + 3600)
    }

    @Test(arguments: [
        (2 * 3600 + 40 * 60, "en_US", "7d · refills 3:40 PM"),
        (2 * 3600 + 0.29, "en_US", "7d · refills 3:00 PM"),
        (2 * 3600 + 40, "en_US", "7d · refills 3:01 PM"),
        (11 * 3600 - 10, "en_US", "7d · refills Tue 12:00 AM"),
        (14 * 3600, "en_US", "7d · refills Tue 3:00 AM"),
        (6 * 86_400 + 2 * 3600, "en_US", "7d · refills Sun 3:00 PM"),
        (2 * 3600 + 40 * 60, "en_GB", "7d · refills 15:40"),
    ] as [(TimeInterval, String, String)])
    func refillReadsAsARoundedLocalClockTime(
        seconds: TimeInterval, localeID: String, text: String
    ) throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: -8 * 3600))
        // Monday at 1:00 PM in the injected time zone.
        clock.now = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 11, day: 30, hour: 13
        )))
        let store = ReadingStore(
            isDemoMode: false, clock: { clock.now }, calendar: calendar,
            locale: Locale(identifier: localeID)
        )

        store.receive(reading(.codex, sevenDayRefillsIn: seconds))

        let potion = try #require(store.displayModel.potion(.codex, .sevenDay))
        #expect(potion.windowDetail == text)
    }

    @Test(arguments: [(40.0, "60%"), (80.5, "19%"), (0, "100%")])
    func levelReadsAsAPercentageThatNeverRoundsUp(percentUsed: Double, text: String) throws {
        let store = makeStore()

        store.receive(reading(.codex, fiveHourUsed: percentUsed))

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.text == text)
    }

    // MARK: - Hidden Tools and the menu bar

    @Test func bothToolsAreHiddenBeforeAnyReading() {
        let store = makeStore()

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
        #expect(store.displayModel.menuBarPotions.isEmpty)
    }

    @Test func aToolAppearsOnceItHasAReading() {
        let store = makeStore()

        store.receive(reading(.codex))

        #expect(store.displayModel.hiddenTools == [.claude])
        #expect(store.displayModel.potions.map(\.tool) == [.codex, .codex])
    }

    @Test func aReadingWithNoWindowsLeavesTheToolHidden() {
        let store = makeStore()

        store.receive(Reading(tool: .claude, windows: [:], takenAt: clock.now))

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    @Test func menuBarShowsTheFiveHourPotionsClaudeFirst() {
        let store = makeStore()

        store.receive(reading(.codex, fiveHourUsed: 85, sevenDayUsed: 1))
        store.receive(reading(.claude, fiveHourUsed: 25, sevenDayUsed: 2))

        #expect(store.displayModel.menuBarPotions == [
            MenuBarPotion(tool: .claude, window: .fiveHour, level: Level(percent: 75), isStale: false),
            MenuBarPotion(tool: .codex, window: .fiveHour, level: Level(percent: 15), isStale: false),
        ])
    }

    @Test(arguments: [
        (100.0, Window.sevenDay, "0%"), (99.5, .sevenDay, "0%"), (97, .sevenDay, "3%"),
        (41, .sevenDay, "59%"), (40, .fiveHour, "60%"), (10, .fiveHour, "60%"),
    ])
    func menuBarShowsTheWindowClosestToEmpty(
        sevenDayUsed: Double, menuBarWindow: Window, menuBarText: String
    ) throws {
        let store = makeStore()
        store.receive(reading(.claude, fiveHourUsed: 40, sevenDayUsed: sevenDayUsed))

        let menuBarPotion = try #require(store.displayModel.menuBarPotions.first)
        #expect(menuBarPotion.window == menuBarWindow)
        #expect(menuBarPotion.level.text == menuBarText)
        #expect(!menuBarPotion.isStale)
        let popoverPotion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(popoverPotion.level.percent == 60)

        clock.advance(by: 31 * 60)
        store.tick()

        #expect(store.displayModel.menuBarPotions.first?.isStale == true)
    }
}

// MARK: - Plans with only one Window

extension ReadingStoreTests {
    /// ChatGPT Pro has no 5h limit, so Codex reports only the 7d Window.
    @Test func menuBarShowsAToolThatOnlyHasASevenDayWindow() {
        let store = makeStore()

        store.receive(Reading(tool: .codex, windows: [
            .sevenDay: WindowReading(percentUsed: 30, resetsAt: clock.now + 86_400),
        ], takenAt: clock.now))

        #expect(store.displayModel.menuBarPotions == [
            MenuBarPotion(tool: .codex, window: .sevenDay, level: Level(percent: 70), isStale: false),
        ])
        #expect(store.displayModel.potions.map(\.window) == [.sevenDay])
    }

    @Test func menuBarGoesBackToTheFiveHourPotionOnceTheSevenDayOneRefills() {
        let store = makeStore()
        store.receive(reading(
            .claude, fiveHourUsed: 40, sevenDayUsed: 95, fiveHourRefillsIn: 7200, sevenDayRefillsIn: 3600
        ))
        #expect(store.displayModel.menuBarPotions.first?.window == .sevenDay)

        clock.advance(by: 3600)
        store.tick()

        #expect(store.displayModel.menuBarPotions.first?.window == .fiveHour)
        #expect(store.displayModel.menuBarPotions.first?.level.percent == 60)
    }
}

// MARK: - Empty state

extension ReadingStoreTests {
    @Test func theSetupStepsShowWhileNoToolHasAReading() {
        let store = makeStore()

        #expect(store.popoverContent == .setup(.problems([:])))
    }

    @Test func aToolsPotionsReplaceTheSetupStepsAsSoonAsItHasAReading() {
        let store = makeStore()

        store.receive(reading(.claude))

        #expect(store.popoverContent == .potions(store.displayModel))
        #expect(!store.displayModel.potions.isEmpty)
    }

    @Test func demoModeNeverShowsTheSetupSteps() {
        let store = ReadingStore(isDemoMode: true, clock: { clock.now })

        #expect(store.popoverContent == .potions(store.displayModel))
    }
}
