import Foundation

/// Where the stopper is, measured from its seat in the neck.
struct StopperPose: Equatable, Sendable {
    /// To the right.
    var x = 0.0
    /// Up.
    var y = 0.0
    /// In radians.
    var tilt = 0.0
    /// Toward the viewer.
    var z = 0.0

    /// Lying on the ground beside the bottle.
    static let onGround = StopperPose(x: -0.96, y: -1.90, tilt: -1.22, z: 0.72)

    static func + (a: Self, b: Self) -> Self {
        StopperPose(x: a.x + b.x, y: a.y + b.y, tilt: a.tilt + b.tilt, z: a.z + b.z)
    }

    static func * (a: Self, scale: Double) -> Self {
        StopperPose(x: a.x * scale, y: a.y * scale, tilt: a.tilt * scale, z: a.z * scale)
    }
}

/// The stopper's way out of the neck when the Potion empties (it pops, tips over the
/// side, and lands with two small bounces) and back in after a Refill. Each way takes
/// about a second.
struct StopperTrip: Sendable {
    /// Whether the stopper is off the bottle, or on its way off.
    private(set) var isOut: Bool
    /// How far along the trip is, in the paths' own time.
    private var time: Double
    /// Where the trip was joined, and how far off its path the stopper was then.
    private var start = 0.0
    private var offset = StopperPose()

    /// Paths are written at an easy pace and played this much faster.
    private static let pace = 1.8
    private static let popTime = 0.42
    private static let landTime = 1.3
    private static let seatTime = 1.62
    private static let settledTime = 3.0

    /// The moments when the stopper nudges the bottle.
    enum Event {
        case popped, seated
    }

    /// Already settled, in the neck or on the ground.
    init(isOut: Bool) {
        self.isOut = isOut
        time = Self.settledTime
    }

    /// Whether the stopper has stopped moving.
    var isSettled: Bool { time >= Self.settledTime }

    /// Sets off the other way, from the nearest point on that path, so changing direction
    /// midway never jumps.
    mutating func turnBack(isOut: Bool) {
        let current = pose
        self.isOut = isOut
        let end = isOut ? Self.landTime : Self.seatTime
        func distance(_ time: Double) -> Double {
            let pose = Self.path(isOut: isOut, at: time)
            // Slightly prefers earlier points, so a full trip starts at its start.
            return hypot(pose.x - current.x, pose.y - current.y) + time * 0.001
        }
        start = stride(from: 0, to: end, by: 0.02).min { distance($0) < distance($1) } ?? 0
        time = start
        offset = current + Self.path(isOut: isOut, at: start) * -1
    }

    /// Moves on by one frame, and says if the stopper just left or reached the neck.
    mutating func step(by seconds: Double) -> Event? {
        guard !isSettled else { return nil }
        let before = time
        time += seconds * Self.pace
        let moment = isOut ? Self.popTime : Self.seatTime
        guard before <= moment, time > moment else { return nil }
        return isOut ? .popped : .seated
    }

    /// Where the stopper is now.
    var pose: StopperPose {
        if isSettled { return isOut ? .onGround : StopperPose() }
        return Self.path(isOut: isOut, at: time) + offset * (1 - Self.ease((time - start) / 0.4))
    }

    private static func ease(_ x: Double) -> Double {
        let x = min(max(x, 0), 1)
        return x * x * (3 - 2 * x)
    }

    private static func path(isOut: Bool, at time: Double) -> StopperPose {
        isOut ? wayOut(at: time) : wayBack(at: time)
    }

    /// Between just above the neck (0) and the ground (1).
    private static func arc(_ along: Double) -> StopperPose {
        let ground = StopperPose.onGround
        let bulge = 0.2 * sin(.pi * along)
        return StopperPose(
            x: ground.x * along - bulge * along,
            y: 0.36 + 2 * along - 4.26 * along * along,
            z: ground.z * along + bulge
        )
    }

    private static func wayOut(at time: Double) -> StopperPose {
        let landingTilt = -1.05
        if time < popTime {
            let k = time / popTime
            return StopperPose(y: 0.36 * k * k, tilt: 0.05 * sin(k * 2 * .pi) * k)
        }
        if time < landTime {
            let along = (time - popTime) / (landTime - popTime)
            var pose = arc(along)
            pose.x += 0.12 * along
            pose.tilt = landingTilt * ease(along)
            return pose
        }
        // Two bounces and a little rock.
        func bounce(from start: Double, lasting length: Double, height: Double) -> Double {
            let k = (time - landTime - start) / length
            return k > 0 && k < 1 ? height * 4 * k * (1 - k) : 0
        }
        let since = time - landTime
        let settled = ease(since / 0.5)
        var pose = StopperPose.onGround
        pose.x += 0.12 * (1 - settled)
        pose.y += bounce(from: 0, lasting: 0.36, height: 0.20) + bounce(from: 0.36, lasting: 0.22, height: 0.06)
        pose.tilt = landingTilt + (pose.tilt - landingTilt) * settled - 0.24 * sin(since * 9) * exp(-since * 4)
        return pose
    }

    private static func wayBack(at time: Double) -> StopperPose {
        let hopTime = 0.22, hoverTime = 1.25
        if time < hopTime {
            let k = sin(time / hopTime * .pi)
            return .onGround + StopperPose(y: 0.05 * k, tilt: -0.14 * k)
        }
        if time < hoverTime {
            let k = (time - hopTime) / (hoverTime - hopTime)
            let along = 1 - (k * 0.55 + ease(k) * 0.45)
            var pose = arc(along)
            pose.tilt = StopperPose.onGround.tilt * ease(along) + 0.16 * sin(.pi * k) * k
            return pose
        }
        if time < seatTime {
            let k = (time - hoverTime) / (seatTime - hoverTime)
            return StopperPose(y: 0.36 * (1 - k * k), tilt: 0.03 * sin(k * 2 * .pi) * (1 - k))
        }
        let since = time - seatTime
        return StopperPose(y: -0.03 * sin(since * 16) * exp(-since * 7))
    }
}
