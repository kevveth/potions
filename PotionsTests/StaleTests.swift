import Foundation
import Testing
@testable import Potions

/// Stale, and the display updates that make it and Refill appear without a new
/// Reading, seen through the ReadingStore display model.
@MainActor
struct StaleTests {
    let clock = TestClock()

    func makeStore() -> ReadingStore {
        ReadingStore(isDemoMode: false, clock: { clock.now })
    }

    func reading(_ tool: Tool, fiveHourUsed: Double = 40, refillsIn: TimeInterval = 86_400) -> Reading {
        Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: fiveHourUsed, resetsAt: clock.now + refillsIn),
            .sevenDay: WindowReading(percentUsed: 10, resetsAt: clock.now + 2 * 86_400),
        ], takenAt: clock.now)
    }

    @Test(arguments: [
        (0.0, false),
        (29 * 60 + 59, false),
        (30 * 60, false),
        (30 * 60 + 1, true),
        (5 * 3600, true),
    ] as [(TimeInterval, Bool)])
    func potionsAreStaleOnceTheirReadingIsOlderThan30Minutes(age: TimeInterval, isStale: Bool) throws {
        let store = makeStore()
        store.receive(reading(.claude))

        clock.advance(by: age)
        store.tick()

        for window in Window.allCases {
            let potion = try #require(store.displayModel.potion(.claude, window))
            #expect(potion.isStale == isStale)
            #expect(potion.readingAge == age)
        }
    }

    @Test(arguments: [
        (10 * 60, nil),
        (40 * 60 + 59, "as of 40m ago"),
        (2 * 3600 + 5 * 60, "as of 2h 5m ago"),
        (3 * 86_400 + 4 * 3600 + 30, "as of 3d 4h ago"),
    ] as [(TimeInterval, String?)])
    func stalePotionsSayHowOldTheirReadingIs(age: TimeInterval, text: String?) throws {
        let store = makeStore()
        store.receive(reading(.codex))

        clock.advance(by: age)
        store.tick()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).staleText == text)
    }

    @Test func menuBarPotionsDimWhenStaleAtAnUnchangedLevel() {
        let store = makeStore()
        store.receive(reading(.claude, fiveHourUsed: 40))
        let fresh = store.displayModel.menuBarPotions

        clock.advance(by: 31 * 60)
        store.tick()

        #expect(fresh == [
            MenuBarPotion(tool: .claude, window: .fiveHour, level: Level(percent: 60), isStale: false),
        ])
        #expect(store.displayModel.menuBarPotions == [
            MenuBarPotion(tool: .claude, window: .fiveHour, level: Level(percent: 60), isStale: true),
        ])
    }

    @Test func menuBarPotionsRefillWithoutANewReading() {
        let store = makeStore()
        store.receive(reading(.codex, fiveHourUsed: 95, refillsIn: 5 * 60))
        #expect(store.displayModel.menuBarPotions == [
            MenuBarPotion(tool: .codex, window: .fiveHour, level: Level(percent: 5), isStale: false),
        ])

        clock.advance(by: 5 * 60)
        store.tick()

        #expect(store.displayModel.menuBarPotions == [
            // The 5h Potion is full again, so the 7d one is now the lower.
            MenuBarPotion(tool: .codex, window: .sevenDay, level: Level(percent: 90), isStale: false),
        ])
    }

    @Test func aNewReadingIsNoLongerStale() throws {
        let store = makeStore()
        store.receive(reading(.claude))
        clock.advance(by: 45 * 60)
        store.tick()

        store.receive(reading(.claude))

        let potion = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(!potion.isStale)
        #expect(potion.staleText == nil)
    }
}
