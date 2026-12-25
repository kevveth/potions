import CoreGraphics
import Foundation
import Metal
import Testing
@testable import Potions

/// That the shaders compile and draw. How it looks is checked with
/// `scripts/render-views.sh`.
@Suite(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
struct PotionRendererTests {
    private func pixels(
        _ percent: Double, shape: PotionShape = PotionShape(), color: PotionColor = .amber,
        effect: PotionEffect = .aurora, isStale: Bool = false
    ) throws -> Data {
        let renderer = try #require(PotionRenderer.shared, "The shaders don't compile")
        let target = try #require(renderer.makeTarget(width: 60, height: 72))
        let image = try #require(renderer.draw(PotionFrame(
            width: 60, height: 72, motion: PotionMotion(level: Level(percent: percent), shape: shape),
            color: color, effect: effect, isStale: isStale, isDark: false
        ), into: target))
        return try #require(image.dataProvider?.data as Data?)
    }

    @Test(arguments: PotionStyle.allCases)
    func theShaderReadsEveryValueItIsSent(style: PotionStyle) {
        let motion = PotionMotion(level: .full, shape: PotionShape(style: style))
        let frame = PotionFrame(
            width: 60, height: 72, motion: motion, color: .amber,
            effect: .aurora, isStale: false, isDark: false
        )
        // The size of the shader's Potion struct, in floats.
        #expect(frame.values.count == 52)
    }

    @Test(arguments: PotionMotionTests.shapes)
    func theCornerIsClearAndTheLiquidIsNot(shape: PotionShape) throws {
        let data = try pixels(100, shape: shape)
        let bytesPerRow = data.count / 72
        #expect(data[3] == 0)
        // The middle of the belly, a third of the way up the square at the bottom.
        #expect(data[52 * bytesPerRow + 30 * 4 + 3] > 250)
    }

    @Test func everyStyleWindowLevelColourAndEffectLooksDifferent() throws {
        var pictures: [Data] = []
        for shape in PotionMotionTests.shapes {
            pictures += try [
                pixels(70, shape: shape, color: .green), pixels(70, shape: shape, isStale: true),
                pixels(40, shape: shape), pixels(0, shape: shape),
            ]
            pictures += try shape.style.effects.map { try pixels(70, shape: shape, effect: $0) }
        }
        #expect(Set(pictures).count == pictures.count)
    }
}
