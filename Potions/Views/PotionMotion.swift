import Foundation

/// How a popover Potion moves: its Level springing or pouring, its liquid sloshing, the
/// bottle rocking, and the stopper leaving and coming back. Plain values stepped by the
/// frame time, so it can be tested without drawing. Lengths are in the shaders' units,
/// where the 5h bottle is about 2 wide.
struct PotionMotion: Sendable {
    /// Which bottle is moving.
    let shape: PotionShape
    /// The Level it's heading for.
    private(set) var level: Level
    /// The Level as drawn, which follows `level`.
    private(set) var shownPercent: Double
    /// Seconds of ambient movement so far. It stands still while the Potion is Stale.
    private(set) var time = 1.4
    /// From 0 to 1 as the Potion turns Low.
    private(set) var lowness: Double
    /// How far the bottle leans, in radians.
    private(set) var lean = 0.0
    /// The liquid surface's slope, side to side and front to back.
    private(set) var slosh = SIMD2<Double>.zero
    /// Rings on the surface after a tap, fading from 1 to 0.
    private(set) var ripple = 0.0
    /// How far the bottle has turned on its base, in radians.
    private(set) var turn = 0.2
    /// The lean a drag is holding the bottle at.
    var heldLean = 0.0

    /// How fast the bottle is being carried, smoothed, in bottle widths a second.
    private var carriedSpeed = SIMD2<Double>.zero
    /// While true, the ambient movement slows to a stop, so an ignored Potion doesn't
    /// distract. A new Level still shows.
    var isIgnored = false
    /// The ambient movement's speed, from 0 (stopped) to 1.
    private(set) var pace = 1.0
    /// Whether it's slowing down, or has stopped.
    private var isSettling = false
    private var levelSpeed = 0.0
    private var leanSpeed = 0.0
    private var sloshSpeed = SIMD2<Double>.zero
    private var turnSpeed = 0.0
    private var isPouring = false
    /// From 0 to 1 as the seated stopper lifts a little to let a Refill in.
    private var lift = 0.0
    private var trip: StopperTrip

    /// At rest at `level`.
    init(level: Level, shape: PotionShape = PotionShape()) {
        self.shape = shape
        self.level = level
        shownPercent = level.percent
        lowness = level.isLow ? 1 : 0
        trip = StopperTrip(isOut: level.readsZero, onGround: shape.stopperOnGround)
    }

    /// Whether the stopper is off, or on its way off, because the Potion is empty.
    var isStopperOut: Bool { trip.isOut }

    /// The stopper's offset and tilt.
    var stopper: StopperPose {
        var pose = trip.pose
        pose.y += lift * lift * (3 - 2 * lift) * 0.16
        return pose
    }

    /// Whether something quicker than the ambient effect is moving, so it's worth
    /// drawing more often.
    var isLively: Bool {
        isPouring || !trip.isSettled || heldLean != 0
            || abs(level.percent - shownPercent) > 0.1
            || abs(lean) + abs(leanSpeed) > 0.01
            || abs(slosh.x) + abs(slosh.y) > 0.01 || ripple > 0.05 || abs(turnSpeed) > 0.05
    }

    /// Whether nothing at all is moving, so there's no need to draw.
    var isResting: Bool {
        pace == 0 && !isLively && abs((level.isLow ? 1 : 0) - lowness) < 0.01
    }

    /// Heads for a new Level. A fall springs down. A rise pours in, because usage within
    /// a Window only grows, so a Level rises only when its Window has refilled.
    mutating func change(to new: Level) {
        guard new != level else { return }
        let change = new.percent - level.percent
        isPouring = change > 0
        sloshSpeed.x += min(max(change * 0.035, -1.6), 1.6)
        sloshSpeed.y += min(max(change * 0.02, -0.8), 0.8)
        level = new
        // If it's Low now, it has to stop again where its glow is bright.
        isSettling = false
    }

    /// Rocks the bottle, away from the side that was tapped.
    mutating func tap(onLeft: Bool) {
        let side = onLeft ? -1.0 : 1
        leanSpeed -= side * 1.5
        turnSpeed += side * 2.6
        sloshSpeed += SIMD2(-side * 2.4, 1.1)
        ripple = 1
    }

    /// Swings the bottle as it's carried about: setting off leaves the top and the liquid
    /// behind, and stopping throws them forward. A steady speed (to the right and up, in
    /// bottle widths a second) changes nothing. Call it once a frame, at rest too.
    mutating func carry(at speed: SIMD2<Double>, for seconds: Double) {
        // Limited, so a flick can't tip the bottle out of its frame.
        let limit = SIMD2(repeating: 12.0)
        let speed = speed.clamped(lowerBound: -limit, upperBound: limit)
        // Smoothed, because the pointer moves in steps.
        let change = (speed - carriedSpeed) * min(1, seconds * 14)
        carriedSpeed += change
        leanSpeed -= change.x * 0.32
        sloshSpeed += change * SIMD2(0.3, 0.1)
    }

    /// Moves on by one frame.
    mutating func step(by seconds: Double, isStale: Bool = false) {
        // A long gap, such as after sleep, must not throw the springs.
        let dt = min(seconds, 0.034)
        stepPace(dt)
        if !isStale { time += dt * pace }
        stepLevel(dt)
        stepLiquid(dt)
        stepStopper(dt)

        let isLow = level.isLow && !isPouring
        lowness += ((isLow ? 1 : 0) - lowness) * min(1, dt * 7)
        ripple *= exp(-dt * 2.1)
        turnSpeed *= exp(-dt * 1.8)
        turn += turnSpeed * dt
    }

    private mutating func stepPace(_ dt: Double) {
        let slowing = 1.2
        if !isIgnored {
            isSettling = false
        } else if !isSettling {
            // The shaders make a Low Potion's glow follow sin(time * 1.5). It must not stop
            // where that's dim, so it starts slowing when it will come to rest at the
            // brightest point, 1 / slowing later.
            isSettling = !level.isLow || cos((time + 1 / slowing) * 1.5 - .pi / 2) > 0.95
        }
        if isSettling {
            pace -= pace * min(1, dt * slowing)
            if pace < 0.01 { pace = 0 }
        } else {
            pace += (1 - pace) * min(1, dt * 5)
        }
    }

    private mutating func stepLevel(_ dt: Double) {
        let gap = level.percent - shownPercent
        if isPouring {
            shownPercent = min(level.percent, shownPercent + dt * (18 + gap * 1.5))
            sloshSpeed.x += sin(time * 8) * 2.6 * dt
            if gap < 0.4 {
                shownPercent = level.percent
                isPouring = false
                levelSpeed = 0
            }
        } else {
            levelSpeed += (gap * 42 - levelSpeed * 8) * dt
            shownPercent = min(max(0, shownPercent + levelSpeed * dt), 100)
        }
    }

    private mutating func stepLiquid(_ dt: Double) {
        leanSpeed += ((heldLean - lean) * 120 - leanSpeed * 9) * dt
        lean += leanSpeed * dt
        sloshSpeed.x += (-slosh.x * 70 - sloshSpeed.x * 2.4 - leanSpeed * 2.2) * dt
        sloshSpeed.y += (-slosh.y * 55 - sloshSpeed.y * 2.4) * dt
        slosh += sloshSpeed * dt
        slosh.clamp(lowerBound: SIMD2(-0.6, -0.3), upperBound: SIMD2(0.6, 0.3))
    }

    private mutating func stepStopper(_ dt: Double) {
        // The stopper leaves once the last of the liquid is gone, and waits beside the
        // bottle until a Refill has poured in.
        let isEmpty = level.readsZero && shownPercent < 1.5
        let shouldBeOut = isEmpty || (trip.isOut && isPouring)
        if shouldBeOut != trip.isOut { trip.turnBack(isOut: shouldBeOut) }
        switch trip.step(by: dt) {
        case .popped:
            leanSpeed += 0.35
        case .seated:
            leanSpeed -= 0.22
            sloshSpeed.y += 0.6
            ripple = max(ripple, 0.4)
        case nil:
            break
        }
        lift += ((isPouring && !trip.isOut ? 1 : 0) - lift) * min(1, dt * 3)
    }

    /// The height of the liquid's surface.
    var surface: Double { shape.surface(at: shownPercent) }
}
