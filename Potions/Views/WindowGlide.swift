import CoreGraphics
import Foundation

/// The floating window's movement after it's thrown: it slows as it glides, bounces softly
/// off the edges of its screen, and stops. Plain values, so it can be tested without a
/// window. Lengths are in points.
struct WindowGlide: Sendable {
    /// Where the window's bottom left corner is now.
    private(set) var origin: CGPoint
    /// In points a second.
    private(set) var velocity: CGVector
    /// Where the corner can be without the Potions leaving the screen.
    private let range: CGRect

    /// Anything slower was a careful drop, and stays where it was put.
    static let slowestThrow = 400.0
    private static let fastest = 3500.0
    /// The share of its speed the window loses each second, as a rate.
    private static let friction = 3.0
    /// The share of its speed the window keeps when it bounces.
    private static let bounce = 0.55
    private static let stopSpeed = 15.0

    /// Nil if the window was let go too slowly to be a throw. `potions` is the part of the
    /// window that must stay on `screen`.
    init?(frame: CGRect, potions: CGRect, velocity: CGVector, screen: CGRect) {
        let speed = hypot(velocity.dx, velocity.dy)
        guard speed >= Self.slowestThrow else { return nil }
        let scale = min(1, Self.fastest / speed)
        self.velocity = CGVector(dx: velocity.dx * scale, dy: velocity.dy * scale)
        origin = frame.origin
        range = CGRect(
            x: screen.minX - (potions.minX - frame.minX), y: screen.minY - (potions.minY - frame.minY),
            width: max(0, screen.width - potions.width), height: max(0, screen.height - potions.height)
        )
    }

    /// Whether it has stopped.
    var isOver: Bool { hypot(velocity.dx, velocity.dy) < Self.stopSpeed }

    /// Moves on by one frame.
    mutating func step(by seconds: Double) {
        // A long gap, such as after sleep, must not make it leap.
        let dt = min(seconds, 0.034)
        Self.move(&origin.x, &velocity.dx, within: range.minX...range.maxX, by: dt)
        Self.move(&origin.y, &velocity.dy, within: range.minY...range.maxY, by: dt)
        let kept = exp(-dt * Self.friction)
        velocity = CGVector(dx: velocity.dx * kept, dy: velocity.dy * kept)
    }

    private static func move(
        _ place: inout CGFloat, _ speed: inout CGFloat, within range: ClosedRange<CGFloat>, by dt: Double
    ) {
        let next = place + speed * dt
        let isLeaving = (next < range.lowerBound && speed < 0) || (next > range.upperBound && speed > 0)
        if isLeaving {
            // Let go beyond the edge, it turns back from there instead of jumping to it.
            if range.contains(place) { place = min(max(next, range.lowerBound), range.upperBound) }
            speed *= -bounce
        } else {
            place = next
        }
    }
}

/// How fast the pointer is moving when a drag ends, from the last moments of it.
struct PointerSpeed: Sendable {
    private var places: [(point: CGPoint, time: TimeInterval)] = []
    private static let memory = 0.1

    /// Notes where the pointer is.
    mutating func add(_ point: CGPoint, at time: TimeInterval) {
        places.removeAll { time - $0.time > Self.memory }
        places.append((point, time))
    }

    /// In points a second. Zero if the pointer was held still before it let go.
    func velocity(at time: TimeInterval) -> CGVector {
        let recent = places.filter { time - $0.time <= Self.memory }
        guard let first = recent.first, let last = recent.last, last.time - first.time > 0.01 else {
            return .zero
        }
        // Up to the release, so a pause just before it counts as slowing down.
        let elapsed = max(time, last.time) - first.time
        return CGVector(dx: (last.point.x - first.point.x) / elapsed, dy: (last.point.y - first.point.y) / elapsed)
    }
}
