import CoreGraphics
import Testing
@testable import Potions

/// What the floating window does when it's thrown.
struct WindowGlideTests {
    private let screen = CGRect(x: 0, y: 0, width: 1400, height: 900)

    private func thrown(from origin: CGPoint, at velocity: CGVector) -> WindowGlide? {
        let frame = CGRect(origin: origin, size: CGSize(width: 300, height: 130))
        return WindowGlide(
            frame: frame, potions: frame.insetBy(dx: 20, dy: 0), velocity: velocity, screen: screen
        )
    }

    /// Every place it passes until it stops.
    private func run(_ glide: inout WindowGlide) -> [CGPoint] {
        var places: [CGPoint] = []
        while !glide.isOver, places.count < 600 {
            glide.step(by: 1 / 60)
            places.append(glide.origin)
        }
        return places
    }

    @Test func aSlowDropStaysWhereItWasPut() {
        #expect(thrown(from: CGPoint(x: 500, y: 300), at: CGVector(dx: 200, dy: 100)) == nil)
    }

    @Test func aThrowGlidesOnAndStopsSoon() throws {
        var glide = try #require(thrown(from: CGPoint(x: 300, y: 300), at: CGVector(dx: 900, dy: 0)))
        let places = run(&glide)
        #expect(places.count < 120)
        #expect((550...650).contains(glide.origin.x) && glide.origin.y == 300)
    }

    @Test(arguments: [
        CGVector(dx: 9000, dy: 0), CGVector(dx: -9000, dy: 0), CGVector(dx: 2000, dy: 9000), CGVector(dx: -5000, dy: -5000),
    ])
    func aHardThrowBouncesAndKeepsThePotionsOnTheScreen(velocity: CGVector) throws {
        var glide = try #require(thrown(from: CGPoint(x: 550, y: 380), at: velocity))
        let places = run(&glide)
        #expect(glide.isOver)
        // The window's clear sides, 20 points each, may leave the screen.
        #expect(places.allSatisfy { (-20...1120).contains($0.x) && (0...770).contains($0.y) })
        let steps = zip(places, places.dropFirst())
        let turnsBack = steps.contains { ($1.x - $0.x) * velocity.dx < 0 || ($1.y - $0.y) * velocity.dy < 0 }
        #expect(turnsBack)
    }

    @Test func letGoBeyondTheEdgeItNeverJumps() throws {
        var glide = try #require(thrown(from: CGPoint(x: 1250, y: 300), at: CGVector(dx: 1000, dy: 0)))
        var last = glide.origin
        for place in run(&glide) {
            #expect(abs(place.x - last.x) < 30)
            last = place
        }
        #expect(glide.origin.x < 1250)
    }

    @Test func thePointersSpeedIsThatOfItsLastMoments() {
        var speed = PointerSpeed()
        for frame in 0...30 { speed.add(CGPoint(x: 0, y: 0), at: Double(frame) / 60) }
        for frame in 1...12 { speed.add(CGPoint(x: Double(frame) * 10, y: 0), at: 0.5 + Double(frame) / 60) }
        #expect(abs(speed.velocity(at: 0.7).dx - 600) < 1)
        // Held still for a moment before letting go.
        #expect(speed.velocity(at: 1) == .zero)
    }
}
