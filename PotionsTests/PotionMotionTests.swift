import Foundation
import Testing
@testable import Potions

/// How a popover Potion moves between Levels, and what its stopper does.
struct PotionMotionTests {
    /// Every style's 5h and 7d bottle.
    static let shapes = PotionStyle.allCases.flatMap { style in
        Window.allCases.map { PotionShape(style: style, window: $0) }
    }

    /// Steps at 60 frames a second, calling `check` after each one.
    private func run(
        _ motion: inout PotionMotion, seconds: Double, isStale: Bool = false,
        check: (PotionMotion) -> Void = { _ in }
    ) {
        for _ in 0..<Int(seconds * 60) {
            motion.step(by: 1 / 60, isStale: isStale)
            check(motion)
        }
    }

    @Test func aFallingLevelSettlesAtTheNewOne() {
        var motion = PotionMotion(level: Level(percent: 80))
        motion.change(to: Level(percent: 45))
        run(&motion, seconds: 5)
        #expect(abs(motion.shownPercent - 45) < 0.1)
        #expect(!motion.isStopperOut)
        #expect(!motion.isLively)
    }

    @Test func aRefillOnlyRises() {
        var motion = PotionMotion(level: Level(percent: 30))
        motion.change(to: .full)
        var last = motion.shownPercent
        run(&motion, seconds: 4) { motion in
            #expect(motion.shownPercent >= last)
            last = motion.shownPercent
        }
        #expect(motion.shownPercent == 100)
    }

    @Test(arguments: PotionMotionTests.shapes)
    func theStopperComesOffAnEmptyPotionInAboutASecond(shape: PotionShape) {
        var motion = PotionMotion(level: Level(percent: 10), shape: shape)
        motion.change(to: .empty)
        while !motion.isStopperOut { motion.step(by: 1 / 60) }
        run(&motion, seconds: 0.5)
        #expect(motion.stopper != shape.stopperOnGround)
        run(&motion, seconds: 1.5)
        #expect(motion.stopper == shape.stopperOnGround)
    }

    @Test(arguments: PotionMotionTests.shapes)
    func theStopperWaitsForTheRefillThenReturns(shape: PotionShape) {
        var motion = PotionMotion(level: .empty, shape: shape)
        #expect(motion.stopper == shape.stopperOnGround)
        motion.change(to: .full)
        while motion.shownPercent < 100 {
            #expect(motion.isStopperOut)
            motion.step(by: 1 / 60)
        }
        run(&motion, seconds: 4)
        #expect(!motion.isStopperOut)
        #expect(abs(motion.stopper.y) < 0.01 && motion.stopper.x == 0)
    }

    @Test(arguments: PotionMotionTests.shapes)
    func theStopperNeverJumpsWhenItTurnsBackMidway(shape: PotionShape) {
        var motion = PotionMotion(level: Level(percent: 10), shape: shape)
        motion.change(to: .empty)
        while !motion.isStopperOut { motion.step(by: 1 / 60) }
        run(&motion, seconds: 0.45)
        motion.change(to: Level(percent: 40))
        var last = motion.stopper
        run(&motion, seconds: 5) { motion in
            #expect(hypot(motion.stopper.x - last.x, motion.stopper.y - last.y) < 0.3)
            last = motion.stopper
        }
        #expect(!motion.isStopperOut)
    }

    @Test func aLowPotionsStopperStaysStill() {
        var motion = PotionMotion(level: Level(percent: 12))
        run(&motion, seconds: 3) { #expect($0.stopper == StopperPose()) }
    }

    @Test func aTapSloshesThenSettles() {
        var motion = PotionMotion(level: Level(percent: 60))
        motion.tap(onLeft: true)
        run(&motion, seconds: 0.1)
        #expect(motion.lean > 0.01 && motion.ripple > 0.5 && motion.isLively)
        run(&motion, seconds: 8)
        #expect(abs(motion.lean) < 0.01 && !motion.isLively)
    }

    /// Carries the bottle at a steady speed for a while.
    private func carry(_ motion: inout PotionMotion, at speed: Double, seconds: Double) -> [Double] {
        (0..<Int(seconds * 60)).map { _ in
            motion.carry(at: SIMD2(speed, 0), for: 1 / 60)
            motion.step(by: 1 / 60)
            return motion.lean
        }
    }

    @Test func aCarriedPotionTrailsThenSwingsForwardThenSettles() {
        var motion = PotionMotion(level: Level(percent: 60))
        let settingOff = carry(&motion, at: 6, seconds: 0.2)
        #expect(settingOff.min() ?? 0 < -0.03)
        // At a steady speed there's nothing left to swing it.
        #expect(abs(carry(&motion, at: 6, seconds: 8).last ?? 1) < 0.01)
        let stopping = carry(&motion, at: 0, seconds: 0.2)
        #expect(stopping.max() ?? 0 > 0.03)
        _ = carry(&motion, at: 0, seconds: 8)
        #expect(!motion.isLively)
    }

    @Test func shakingAPotionHardNeverTipsItOver() {
        var motion = PotionMotion(level: Level(percent: 60))
        for shake in 0..<20 {
            let leans = carry(&motion, at: shake.isMultiple(of: 2) ? 500 : -500, seconds: 0.28)
            #expect(leans.allSatisfy { abs($0) < 0.42 })
        }
    }

    @Test func anIgnoredPotionComesToRestAndWakesAgain() {
        var motion = PotionMotion(level: Level(percent: 60))
        motion.isIgnored = true
        run(&motion, seconds: 6)
        #expect(motion.isResting)
        let time = motion.time
        run(&motion, seconds: 2)
        #expect(motion.time == time)

        motion.isIgnored = false
        run(&motion, seconds: 1)
        #expect(!motion.isResting && motion.pace > 0.9 && motion.time > time)
    }

    @Test(arguments: [0.0, 0.7, 1.9, 3.1])
    func aLowPotionRestsWhereItsGlowIsBright(ignoredAfter seconds: Double) {
        var motion = PotionMotion(level: Level(percent: 12))
        run(&motion, seconds: seconds)
        motion.isIgnored = true
        run(&motion, seconds: 12)
        #expect(motion.isResting)
        #expect(sin(motion.time * 1.5) > 0.8)
    }

    @Test func aRestingPotionStillShowsANewLevel() {
        var motion = PotionMotion(level: Level(percent: 60))
        motion.isIgnored = true
        run(&motion, seconds: 6)
        motion.change(to: Level(percent: 12))
        #expect(!motion.isResting)
        run(&motion, seconds: 14)
        #expect(motion.isResting && abs(motion.shownPercent - 12) < 0.2)
        #expect(motion.lowness > 0.98 && sin(motion.time * 1.5) > 0.8)
    }

    @Test func theEffectStandsStillWhileStale() {
        var motion = PotionMotion(level: Level(percent: 60))
        let time = motion.time
        run(&motion, seconds: 1, isStale: true)
        #expect(motion.time == time)
        run(&motion, seconds: 1)
        #expect(motion.time > time)
    }

    @Test(arguments: PotionMotionTests.shapes)
    func aHigherLevelStandsHigherInTheBottle(shape: PotionShape) {
        let surfaces = stride(from: 0.0, through: 100, by: 5).map {
            PotionMotion(level: Level(percent: $0), shape: shape).surface
        }
        #expect(zip(surfaces, surfaces.dropFirst()).allSatisfy { $0 < $1 })
    }
}
