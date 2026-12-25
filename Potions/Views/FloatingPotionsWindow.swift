import AppKit
import SwiftUI

/// The floating window that "Keep on screen" opens: just the Potions, with no frame or
/// background, above other windows on every Space, so they can stay in sight. Dragging a
/// Potion carries the window, and a right-click has the way to close it. It never takes
/// the keyboard from the app being used. There is at most one.
@MainActor
final class FloatingPotionsWindow: NSObject, NSWindowDelegate {
    static let shared = FloatingPotionsWindow()

    /// Whether the window was open, saved so it reopens at the next launch.
    static let isOpenKey = "floatingWindowOpen"
    private let defaults: UserDefaults
    /// macOS saves the window's position under this name. Nil saves none (tests).
    private let frameName: String?
    /// The one window, made the first time it's shown and kept after it closes.
    private(set) var panel: NSPanel?

    /// `defaults` holds the saved "open" flag and `frameName` names the saved
    /// position. Tests pass their own defaults and no frame name.
    init(defaults: UserDefaults = .standard, frameName: String? = "FloatingPotionsWindow") {
        self.defaults = defaults
        self.frameName = frameName
    }

    /// Whether the panel is open, including while another window covers it.
    var isOpen: Bool { panel?.isVisible ?? false }

    /// Opens the window and requests a Reading, or brings an open window forward.
    func show(store: ReadingStore) {
        let wasOpen = isOpen
        let panel = panel ?? makePanel(store: store)
        self.panel = panel
        defaults.set(true, forKey: Self.isOpenKey)
        panel.orderFrontRegardless()
        if !wasOpen { Task { await store.windowOpened() } }
    }

    /// Reopens the window at launch if it was open when the app last quit.
    func restore(store: ReadingStore) {
        if defaults.bool(forKey: Self.isOpenKey) { show(store: store) }
    }

    /// Closes the window.
    @objc func close() {
        panel?.close()
    }

    /// Closing the window (not quitting the app) clears the saved flag, so the next
    /// launch doesn't reopen it.
    func windowWillClose(_ notification: Notification) {
        defaults.set(false, forKey: Self.isOpenKey)
    }

    private func makePanel(store: ReadingStore) -> NSPanel {
        let panel = FloatingPanel(
            contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.title = "Potions"
        panel.isOpaque = false
        panel.backgroundColor = .clear
        // The Potions draw their own shadows.
        panel.hasShadow = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // A panel hides when its app isn't active by default, and a menu-bar app
        // almost never is.
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.menu = makeMenu()

        let host = NSHostingView(rootView: FloatingPotionsView(store: store) { [weak self] size in
            // After the layout that reported it.
            DispatchQueue.main.async { self?.fit(to: size) }
        })
        // Inside a plain view, so only `fit` ever changes the window's size.
        let container = NSView()
        container.addSubview(host)
        panel.contentView = container
        let size = host.fittingSize
        panel.setContentSize(size)
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]

        let restored = frameName.map { panel.setFrameUsingName($0) } ?? false
        // A position saved on a display that's gone would leave it out of reach. The
        // window's edges are clear, so they don't count.
        let isInReach = NSScreen.screens.contains {
            $0.visibleFrame.intersects(panel.frame.insetBy(dx: 30, dy: 30))
        }
        if restored, isInReach {
            panel.setFrame(Self.frame(fitting: size, from: panel.frame, on: nil), display: false)
        } else if let screen = NSScreen.main?.visibleFrame {
            // A corner, out of the way of the work in the middle.
            panel.setFrameOrigin(NSPoint(x: screen.maxX - panel.frame.width - 12, y: screen.minY + 12))
        }
        if let frameName { panel.setFrameAutosaveName(frameName) }
        return panel
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(withTitle: "Take off screen", action: #selector(close), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit Potions", action: #selector(NSApplication.terminate), keyEquivalent: ""
        ).target = NSApplication.shared
        return menu
    }

    /// Resizes the window when what it shows changes, such as when a Tool is hidden.
    private func fit(to size: CGSize) {
        guard let panel, size.width > 0, size.height > 0 else { return }
        let frame = Self.frame(fitting: size, from: panel.frame, on: panel.screen?.visibleFrame)
        if frame != panel.frame { panel.setFrame(frame, display: true) }
    }

    /// The frame of this size that keeps the Potions where they stand: the bottom edge and
    /// the middle stay put. A window that was wholly on `screen` stays wholly on it.
    static func frame(fitting size: CGSize, from old: NSRect, on screen: NSRect?) -> NSRect {
        // Whole, even points, so the middle doesn't creep as sizes change.
        let width = (size.width / 2).rounded(.up) * 2
        var frame = NSRect(
            x: old.midX - width / 2, y: old.minY, width: width, height: size.height.rounded(.up)
        )
        if let screen, screen.contains(old) {
            frame.origin.x = max(screen.minX, min(frame.minX, screen.maxX - frame.width))
            frame.origin.y = max(screen.minY, min(frame.minY, screen.maxY - frame.height))
        }
        return frame
    }
}

/// Shows its menu on a right-click or Control-click anywhere on the Potions, before the
/// views under the pointer can take the click.
private final class FloatingPanel: NSPanel {
    override func sendEvent(_ event: NSEvent) {
        let isMenuClick = event.type == .rightMouseDown
            || (event.type == .leftMouseDown && event.modifierFlags.contains(.control))
        guard isMenuClick, let menu, let contentView else { return super.sendEvent(event) }
        NSMenu.popUpContextMenu(menu, with: event, for: contentView)
    }
}
