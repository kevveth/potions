import AppKit
import QuartzCore

/// The floating window's panel. It shows its menu on a right-click or Control-click
/// anywhere on the Potions, before the views under the pointer can take the click, and it
/// glides when it's thrown.
final class FloatingPanel: NSPanel {
    private var glide: WindowGlide?
    private var link: CADisplayLink?
    private var lastFrame: CFTimeInterval?

    /// Whether it's moving by itself after a throw.
    var isGliding: Bool { glide != nil }

    /// The part of the window that a bounce keeps on the screen: all but the clear space
    /// around the Potions.
    private var potions: NSRect {
        let margins = FloatingPotionsView.margins
        return NSRect(
            x: frame.minX + margins.leading, y: frame.minY,
            width: frame.width - margins.leading - margins.trailing, height: frame.height - margins.top
        )
    }

    /// Lets go of the window at this speed, in points a second. Too slow, and it stays.
    func throwAway(at velocity: CGVector) {
        stopGliding()
        guard let screen = screen?.visibleFrame, let glide = WindowGlide(
            frame: frame, potions: potions, velocity: velocity, screen: screen
        ) else { return }
        self.glide = glide
        let link = displayLink(target: self, selector: #selector(step))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    /// Stops where it is, such as when it's caught.
    func stopGliding() {
        guard glide != nil else { return }
        // The link keeps the panel alive until it's invalidated.
        link?.invalidate()
        link = nil
        lastFrame = nil
        glide = nil
        savePosition()
    }

    /// macOS saves the position itself only when it did the dragging.
    func savePosition() {
        if !frameAutosaveName.isEmpty { saveFrame(usingName: frameAutosaveName) }
    }

    @objc private func step(_ link: CADisplayLink) {
        guard var glide else { return }
        defer { lastFrame = link.timestamp }
        guard let lastFrame else { return }
        glide.step(by: link.timestamp - lastFrame)
        self.glide = glide
        setFrameOrigin(glide.origin)
        if glide.isOver { stopGliding() }
    }

    override func close() {
        stopGliding()
        super.close()
    }

    override func sendEvent(_ event: NSEvent) {
        // Any press catches it.
        if event.type == .leftMouseDown || event.type == .rightMouseDown { stopGliding() }
        let isMenuClick = event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        guard isMenuClick, let menu, let contentView else { return super.sendEvent(event) }
        NSMenu.popUpContextMenu(menu, with: event, for: contentView)
    }
}
