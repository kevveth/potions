import Foundation
import Testing
@testable import Potions

/// The words VoiceOver reads for the popover and the menu bar, seen through the
/// ReadingStore display model.
@MainActor
struct PotionWordsTests {
    let clock = TestClock()

    /// A fixed calendar and locale, so refill times read the same everywhere.
    func makeStore() throws -> ReadingStore {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(secondsFromGMT: -8 * 3600))
        // Monday at 1:00 PM in the injected time zone.
        clock.now = try #require(calendar.date(from: DateComponents(
            year: 2026, month: 11, day: 30, hour: 13
        )))
        return ReadingStore(
            isDemoMode: false, clock: { clock.now }, calendar: calendar,
            locale: Locale(identifier: "en_US")
        )
    }

    func reading(
        _ tool: Tool, fiveHourUsed: Double = 58, sevenDayUsed: Double = 10
    ) -> Reading {
        Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: fiveHourUsed, resetsAt: clock.now + 2 * 3600 + 40 * 60),
            .sevenDay: WindowReading(percentUsed: sevenDayUsed, resetsAt: clock.now + 86_400),
        ], takenAt: clock.now)
    }

    @Test func aFreshPotionSaysItsToolWindowLevelAndRefill() throws {
        let store = try makeStore()
        store.receive(reading(.claude))

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))

        #expect(potion.windowDetail == "5h · refills 3:40 PM")
        #expect(potion.refillText == "refills in 2h 40m")
        #expect(potion.headline == "42% left")
        #expect(potion.spokenLabel == "Claude 5h")
        #expect(potion.spokenValue == "42% left, refills 3:40 PM, in 2h 40m")
    }

    @Test func aStalePotionAlsoSaysHowOldItsReadingIs() throws {
        let store = try makeStore()
        store.receive(reading(.codex))
        clock.advance(by: 40 * 60)
        store.tick()

        let potion = try #require(store.displayModel.potion(.codex, .fiveHour))

        #expect(potion.spokenLabel == "Codex 5h")
        #expect(potion.spokenValue == "42% left, refills 3:40 PM, in 2h 0m, as of 40m ago")
    }

    @Test func aFullPotionSaysItIsFullWithoutARefillTime() throws {
        let store = try makeStore()
        store.receive(Reading(tool: .claude, windows: [
            .fiveHour: WindowReading(percentUsed: 58, resetsAt: clock.now - 60),
        ], takenAt: clock.now))

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))

        #expect(potion.windowDetail == "5h")
        #expect(potion.refillText == "full")
        #expect(potion.spokenValue == "100% left, full")
    }

    @Test func theMenuBarNamesEachToolsPotionAndMarksStaleOnes() throws {
        let store = try makeStore()
        store.receive(reading(.claude))
        clock.advance(by: 40 * 60)
        store.tick()
        store.receive(reading(.codex, fiveHourUsed: 10))

        #expect(store.displayModel.menuBarSpokenText == "Claude 5h 42%, stale, Codex 5h 90%")
    }

    @Test func theMenuBarSaysTheSevenDayPotionWhenItReadsZero() throws {
        let store = try makeStore()
        store.receive(reading(.claude, sevenDayUsed: 100))

        #expect(store.displayModel.menuBarSpokenText == "Claude 7d 0%")
    }

    @Test func theMenuBarNamesTheSevenDayPotionWhenItIsLower() throws {
        let store = try makeStore()
        store.receive(reading(.claude, sevenDayUsed: 97))

        #expect(store.displayModel.menuBarSpokenText == "Claude 7d 3%")
    }

    @Test func theMenuBarSaysWhenThereAreNoReadings() throws {
        let store = try makeStore()

        #expect(store.displayModel.menuBarSpokenText == "Potions: no limits to show")
    }
}
