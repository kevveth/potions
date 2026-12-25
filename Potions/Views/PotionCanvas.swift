import AppKit
import SwiftUI

/// Shows a Potion drawn by `PotionRenderer`, keeps it moving, and lets it be tapped or
/// dragged to slosh the liquid.
struct PotionCanvas: NSViewRepresentable {
    /// What to draw, apart from how it's moving.
    struct Look: Equatable {
        /// Which bottle to draw.
        var shape: PotionShape
        /// The Level to show.
        var level: Level
        /// The Tool's colour preset.
        var color: PotionColor
        /// What moves inside the liquid.
        var effect: PotionEffect
        /// Whether the Reading is Stale.
        var isStale: Bool
        /// While false, one still frame is drawn.
        var isAnimated: Bool
    }

    /// The canvas's height for each point of width. The bottle fills the square at the
    /// bottom, and the rest is room for the stopper to jump.
    static let heightRatio = 1.2
    /// The part of that square the bottle covers, counted from the bottom left.
    static let bottle = CGRect(x: 0.18, y: 0.054, width: 0.64, height: 0.886)

    let renderer: PotionRenderer
    let look: Look

    func makeNSView(context: Context) -> CanvasView {
        CanvasView(renderer: renderer, look: look)
    }

    func updateNSView(_ view: CanvasView, context: Context) {
        view.look = look
    }

    /// Draws the frames, one display refresh at a time.
    final class CanvasView: NSView {
        var look: Look {
            didSet { if look != oldValue { lookChanged(from: oldValue) } }
        }
        private let renderer: PotionRenderer
        private var motion: PotionMotion
        private var target: PotionTarget?
        private var image: CGImage?
        private var link: CADisplayLink?
        private var lastFrame: CFTimeInterval?
        private var isDrawing = false
        private var dragStart: CGFloat?
        private var hasDragged = false

        /// Sharper than any display's scale, because the shader doesn't smooth the edges
        /// inside the bottle. Shrinking the image does.
        private static let pixelsPerPoint = 3.0

        init(renderer: PotionRenderer, look: Look) {
            self.renderer = renderer
            self.look = look
            motion = PotionMotion(level: look.level, shape: look.shape)
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) { fatalError("Not used from a nib") }

        private func lookChanged(from old: Look) {
            if look.shape != old.shape {
                motion = PotionMotion(level: look.level, shape: look.shape)
            } else if look.isAnimated {
                motion.change(to: look.level)
            } else if look.level != old.level {
                // Nothing animates while the Potion is off screen: it jumps instead.
                motion = PotionMotion(level: look.level, shape: look.shape)
            }
            updateLink()
            if !look.isAnimated { drawStill() }
        }

        // MARK: Frames

        override func setFrameSize(_ newSize: NSSize) {
            super.setFrameSize(newSize)
            let width = Int((newSize.width * Self.pixelsPerPoint).rounded())
            let height = Int((newSize.height * Self.pixelsPerPoint).rounded())
            guard target?.width != width || target?.height != height else { return }
            target = renderer.makeTarget(width: width, height: height)
            // At once, so the Potion never appears blank.
            drawStill()
        }

        override func viewDidChangeEffectiveAppearance() {
            super.viewDidChangeEffectiveAppearance()
            drawStill()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateLink()
        }

        private func updateLink() {
            guard look.isAnimated, window != nil else {
                // The link keeps this view alive until it's invalidated.
                link?.invalidate()
                link = nil
                return
            }
            guard link == nil else { return }
            lastFrame = nil
            let link = displayLink(target: self, selector: #selector(step))
            link.add(to: .main, forMode: .common)
            self.link = link
        }

        @objc private func step(_ link: CADisplayLink) {
            // The effects drift slowly enough for half the frames, which saves energy.
            let interval = motion.isLively ? 1.0 / 60 : 1.0 / 30
            guard let last = lastFrame else {
                lastFrame = link.timestamp
                return
            }
            let elapsed = link.timestamp - last
            // A little early is fine: the next refresh would be later still.
            guard elapsed > interval * 0.9, !isDrawing, let target else { return }
            lastFrame = link.timestamp
            motion.step(by: elapsed, isStale: look.isStale)
            isDrawing = true
            renderer.draw(frame(for: target), into: target) { image in
                Task { @MainActor in self.finish(image) }
            }
        }

        private func finish(_ image: PotionImage) {
            isDrawing = false
            show(image.cgImage)
        }

        private func drawStill() {
            // A frame being drawn into another target still finishes, so make a new one.
            guard let current = target else { return }
            guard let target = isDrawing
                ? renderer.makeTarget(width: current.width, height: current.height) : current
            else { return }
            show(renderer.draw(frame(for: target), into: target))
        }

        private func frame(for target: PotionTarget) -> PotionFrame {
            PotionFrame(
                width: target.width, height: target.height, motion: motion, color: look.color,
                effect: look.effect, isStale: look.isStale,
                isDark: effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            )
        }

        private func show(_ image: CGImage?) {
            self.image = image ?? self.image
            needsDisplay = true
        }

        override func draw(_ dirtyRect: NSRect) {
            guard let image, let context = NSGraphicsContext.current?.cgContext else { return }
            context.interpolationQuality = .high
            context.draw(image, in: bounds)
        }

        // MARK: Tapping and dragging

        /// Only the bottle itself, so the space around it never blocks a neighbour.
        override func hitTest(_ point: NSPoint) -> NSView? {
            let side = bounds.width
            let bottle = PotionCanvas.bottle.applying(CGAffineTransform(scaleX: side, y: side))
            guard look.isAnimated, bottle.contains(convert(point, from: superview)) else { return nil }
            return self
        }

        /// Dragging the bottle sloshes it, rather than moving the floating window.
        override var mouseDownCanMoveWindow: Bool { false }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            dragStart = event.locationInWindow.x
            hasDragged = false
        }

        override func mouseDragged(with event: NSEvent) {
            guard let dragStart else { return }
            let distance = event.locationInWindow.x - dragStart
            if abs(distance) > 3 { hasDragged = true }
            if hasDragged { motion.heldLean = min(max(distance / bounds.width * 1.3, -0.42), 0.42) }
        }

        override func mouseUp(with event: NSEvent) {
            guard dragStart != nil else { return }
            dragStart = nil
            motion.heldLean = 0
            if !hasDragged {
                motion.tap(onLeft: convert(event.locationInWindow, from: nil).x < bounds.midX)
            }
        }
    }
}
