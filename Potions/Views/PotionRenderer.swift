import CoreGraphics
import Foundation
import Metal
import OSLog

/// Everything the shaders need to draw one frame of a popover Potion.
struct PotionFrame: Sendable {
    /// In pixels. Taller than wide: the bottle fills a square at the bottom.
    var width: Int
    var height: Int
    /// The Potion's Level, tilt and stopper at this moment, and which bottle it is.
    var motion: PotionMotion
    /// The Tool's colour preset, before Low or Stale changes it.
    var color: PotionColor
    /// What moves inside the liquid.
    var effect: PotionEffect
    /// Drained of colour, because the Reading may no longer be right.
    var isStale: Bool
    /// Whether it's drawn on a dark background.
    var isDark: Bool

    /// How many colours the shader's `Potion` struct has room for.
    private static let paletteSize = 8

    private var palette: PotionPalette {
        let style = motion.shape.style
        if isStale, style == .smooth { return .smoothStale }
        return color.palette(style).mixed(with: .low(style), by: motion.lowness)
    }

    /// In the order of the shader's `Potion` struct.
    var values: [Float] {
        let stopper = motion.stopper
        let colors = palette.colors
        let unused = Array(repeating: SIMD3<Float>.zero, count: Self.paletteSize - colors.count)
        // The slope is the liquid's own, so a leaning bottle's liquid stays level.
        let slope = motion.slosh.x - tan(motion.lean)
        let numbers: [Double] = [
            slope, motion.slosh.y, Double(width), Double(height),
            motion.time, motion.surface, isDark ? 1 : 0, isStale ? 1 : 0,
            motion.shownPercent > 0.4 ? 1 : 0, motion.lean, isStale ? 0 : motion.lowness, motion.ripple,
        ]
        return [stopper.x, stopper.y, stopper.tilt, stopper.z].map { Float($0) }
            + (colors + unused).flatMap { [$0.x, $0.y, $0.z, 1] }
            + numbers.map { Float($0) }
            + [effect.shaderIndex, Float(motion.turn), motion.shape.isTall ? 1 : 0, 0]
    }
}

/// Draws popover Potions with Metal into images, which any view can show and which the
/// render scripts can capture.
///
/// Unchecked because Metal's queue and pipelines are safe to use from any thread, but not
/// every SDK says so.
final class PotionRenderer: @unchecked Sendable {
    /// Nil on a Mac without Metal, where `FlatPotionView` is drawn instead. The first use
    /// compiles the shaders, which takes a moment, so the app does that at launch.
    static let shared = PotionRenderer()

    private let queue: any MTLCommandQueue
    /// One per style.
    private let pipelines: [PotionStyle: any MTLRenderPipelineState]

    private init?() {
        guard let device = MTLCreateSystemDefaultDevice(), let queue = device.makeCommandQueue() else {
            return nil
        }
        var pipelines: [PotionStyle: any MTLRenderPipelineState] = [:]
        do {
            for style in PotionStyle.allCases {
                let library = try device.makeLibrary(source: PotionShader.source(for: style), options: nil)
                let descriptor = MTLRenderPipelineDescriptor()
                descriptor.vertexFunction = library.makeFunction(name: "potionVertex")
                descriptor.fragmentFunction = library.makeFunction(name: "potionFragment")
                descriptor.colorAttachments[0].pixelFormat = PotionTarget.pixelFormat
                pipelines[style] = try device.makeRenderPipelineState(descriptor: descriptor)
            }
        } catch {
            Logger().error("Couldn't compile the Potion shaders: \(error, privacy: .public)")
            return nil
        }
        self.pipelines = pipelines
        self.queue = queue
    }

    /// Something to draw frames of this size into.
    func makeTarget(width: Int, height: Int) -> PotionTarget? {
        PotionTarget(device: queue.device, width: width, height: height)
    }

    /// Draws a frame and waits for it. For still frames, which must show at once.
    func draw(_ frame: PotionFrame, into target: PotionTarget) -> CGImage? {
        guard let commands = encode(frame, into: target) else { return nil }
        commands.commit()
        commands.waitUntilCompleted()
        return target.makeImage()
    }

    /// Draws a frame without waiting, then calls `completion` on a Metal thread. Don't
    /// draw into the same target again before then.
    func draw(
        _ frame: PotionFrame, into target: PotionTarget,
        completion: @escaping @Sendable (PotionImage) -> Void
    ) {
        guard let commands = encode(frame, into: target) else { return completion(PotionImage(cgImage: nil)) }
        commands.addCompletedHandler { _ in completion(PotionImage(cgImage: target.makeImage())) }
        commands.commit()
    }

    private func encode(_ frame: PotionFrame, into target: PotionTarget) -> (any MTLCommandBuffer)? {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        pass.colorAttachments[0].storeAction = .store
        guard let pipeline = pipelines[frame.motion.shape.style],
              let commands = queue.makeCommandBuffer(),
              let encoder = commands.makeRenderCommandEncoder(descriptor: pass)
        else { return nil }

        let values = frame.values
        encoder.setRenderPipelineState(pipeline)
        encoder.setFragmentBytes(values, length: values.count * MemoryLayout<Float>.stride, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()

        guard let copy = commands.makeBlitCommandEncoder() else { return nil }
        copy.copy(
            from: target.texture, sourceSlice: 0, sourceLevel: 0,
            sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
            sourceSize: MTLSize(width: target.width, height: target.height, depth: 1),
            to: target.pixels, destinationOffset: 0,
            destinationBytesPerRow: target.bytesPerRow,
            destinationBytesPerImage: target.bytesPerRow * target.height
        )
        copy.endEncoding()
        return commands
    }
}

/// A finished frame, or nil if it couldn't be drawn. Unchecked because a CGImage never
/// changes once made.
struct PotionImage: @unchecked Sendable {
    /// The frame.
    let cgImage: CGImage?
}

/// The memory one Potion's frames are drawn into, kept from frame to frame.
///
/// Unchecked because only one frame is drawn into a target at a time.
final class PotionTarget: @unchecked Sendable {
    fileprivate static let pixelFormat = MTLPixelFormat.rgba8Unorm
    /// In pixels.
    let width: Int
    /// In pixels.
    let height: Int
    fileprivate let texture: any MTLTexture
    fileprivate let pixels: any MTLBuffer
    fileprivate let bytesPerRow: Int

    fileprivate init?(device: any MTLDevice, width: Int, height: Int) {
        guard width > 0, height > 0 else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: Self.pixelFormat, width: width, height: height, mipmapped: false
        )
        descriptor.usage = .renderTarget
        descriptor.storageMode = .private
        // Some GPUs need each row to start at a multiple of 256 bytes.
        bytesPerRow = (width * 4 + 255) / 256 * 256
        guard let texture = device.makeTexture(descriptor: descriptor),
              let pixels = device.makeBuffer(length: bytesPerRow * height, options: .storageModeShared)
        else { return nil }
        self.width = width
        self.height = height
        self.texture = texture
        self.pixels = pixels
    }

    /// Copies the pixels, so the next frame can't change this one.
    fileprivate func makeImage() -> CGImage? {
        let data = Data(bytes: pixels.contents(), count: pixels.length)
        guard let provider = CGDataProvider(data: data as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB)
        else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: bytesPerRow, space: space,
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}
