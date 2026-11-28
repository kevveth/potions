import Foundation
import Testing
@testable import Potions

/// Demo mode, seen through the ReadingStore display model. No CLIs are involved.
@MainActor
struct DemoModeTests {
    let clock = TestClock()

    func makeStore(isDemoMode: Bool = true) -> ReadingStore {
        ReadingStore(isDemoMode: isDemoMode, clock: { clock.now })
    }

    /// Runs Demo mode for a while, collecting one Potion's Level every 2 seconds.
    func levels(
        of tool: Tool, _ window: Window, in store: ReadingStore, over seconds: Int
    ) throws -> [Double] {
        try stride(from: 0, to: seconds, by: 2).map { _ in
            clock.advance(by: 2)
            store.tick()
            return try #require(store.displayModel.potion(tool, window)).level.percent
        }
    }

    @Test func demoModeShowsAllFourPotionsStraightAway() {
        let store = makeStore()

        #expect(store.displayModel.potions.count == 4)
        #expect(store.displayModel.hiddenTools.isEmpty)
        #expect(store.displayModel.potions.allSatisfy { $0.nextRefill != nil })
    }

    @Test(arguments: Tool.allCases, Window.allCases)
    func demoPotionsDrainAndRefill(tool: Tool, window: Window) throws {
        let store = makeStore()

        let levels = try levels(of: tool, window, in: store, over: 800)

        let changes = zip(levels, levels.dropFirst()).map { $1 - $0 }
        #expect(changes.contains { $0 < 0 }, "drains")
        #expect(changes.contains { $0 > 50 }, "refills")
        #expect(levels.contains { $0 < 20 }, "gets Low")
        #expect(levels.allSatisfy { (0...100).contains($0) })
    }

    @Test func demoCodexGoesStaleForAWhileAndHoldsItsLevel() throws {
        let store = makeStore()
        var codex: [PotionDisplay] = []
        var claudeWasStale = false
        for _ in stride(from: 0, to: 200, by: 2) {
            clock.advance(by: 2)
            store.tick()
            codex.append(try #require(store.displayModel.potion(.codex, .sevenDay)))
            claudeWasStale = claudeWasStale
                || store.displayModel.potions.contains { $0.tool == .claude && $0.isStale }
        }

        let stale: [PotionDisplay] = codex.filter { $0.isStale }
        // Each unbroken run of Stale Potions is one spell.
        var spells: [[Double]] = []
        for (index, potion) in codex.enumerated() where potion.isStale {
            if index > 0, codex[index - 1].isStale {
                spells[spells.count - 1].append(potion.level.percent)
            } else {
                spells.append([potion.level.percent])
            }
        }
        let recovers: Bool = zip(codex, codex.dropFirst()).contains { pair in
            pair.0.isStale && !pair.1.isStale
        }
        #expect(codex.first?.isStale == false, "starts fresh")
        #expect(!stale.isEmpty, "goes Stale")
        #expect(recovers, "recovers")
        #expect(spells.count >= 2)
        #expect(spells.allSatisfy { $0.count > 1 && Set($0).count == 1 }, "holds still while Stale")
        #expect(stale.allSatisfy { $0.staleText == "as of 40m ago" })
        #expect(!claudeWasStale)
    }

    @Test func turningDemoModeOffDiscardsItsMadeUpReadings() {
        let store = makeStore()

        store.isDemoMode = false
        clock.advance(by: 10)
        store.tick()

        #expect(store.displayModel.potions.isEmpty)
        #expect(store.displayModel.hiddenTools == [.claude, .codex])
    }

    @Test func turningDemoModeOnShowsPotionsStraightAway() {
        let store = makeStore(isDemoMode: false)

        store.isDemoMode = true

        #expect(store.displayModel.potions.count == 4)
    }

    @Test func turningDemoModeOnReplacesEarlierReadings() throws {
        let store = makeStore(isDemoMode: false)
        store.receive(Reading(tool: .claude, windows: [
            .fiveHour: WindowReading(percentUsed: 99, resetsAt: clock.now + 60),
        ], takenAt: clock.now))

        store.isDemoMode = true

        // Demo mode's Claude 5h Potion starts 28% used, not the earlier 99%.
        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 72)
        #expect(store.displayModel.potions.count == 4)
    }

    @Test func tickShowsRefillWhenDemoModeIsOff() throws {
        let store = makeStore(isDemoMode: false)
        store.receive(Reading(tool: .claude, windows: [
            .fiveHour: WindowReading(percentUsed: 99, resetsAt: clock.now + 60),
        ], takenAt: clock.now))

        clock.advance(by: 61)
        store.tick()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level == .full)
    }
}
