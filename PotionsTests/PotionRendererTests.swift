import CoreGraphics
import Foundation
import Metal
import Testing
@testable import Potions

/// That the shader compiles and draws. How it looks is checked with
/// `scripts/render-views.sh`.
@Suite(.enabled(if: MTLCreateSystemDefaultDevice() != nil))
struct PotionRendererTests {
    private func pixels(
        _ percent: Double, color: PotionColor = .amber, effect: PotionEffect = .aurora
    ) throws -> Data {
        let renderer = try #require(PotionRenderer.shared, "The shader doesn't compile")
        let target = try #require(renderer.makeTarget(width: 60, height: 72))
        let image = try #require(renderer.draw(PotionFrame(
            width: 60, height: 72, motion: PotionMotion(level: Level(percent: percent)),
            color: color, effect: effect, isStale: false, isDark: false
        ), into: target))
        return try #require(image.dataProvider?.data as Data?)
    }

    @Test func theShaderReadsEveryValueItIsSent() {
        let frame = PotionFrame(
            width: 60, height: 72, motion: PotionMotion(level: .full), color: .amber,
            effect: .aurora, isStale: false, isDark: false
        )
        // The size of the shader's Potion struct, in floats.
        #expect(frame.values.count == 52)
    }

    @Test func theCornerIsClearAndTheLiquidIsNot() throws {
        let data = try pixels(100)
        let bytesPerRow = data.count / 72
        #expect(data[3] == 0)
        // The middle of the belly, a third of the way up the square at the bottom.
        #expect(data[52 * bytesPerRow + 30 * 4 + 3] > 250)
    }

    @Test func levelsColoursAndEffectsLookDifferent() throws {
        let pictures = try [
            pixels(70), pixels(40), pixels(0), pixels(70, color: .green),
            pixels(70, effect: .orbs), pixels(70, effect: .crystal),
        ]
        #expect(Set(pictures).count == pictures.count)
    }
}
