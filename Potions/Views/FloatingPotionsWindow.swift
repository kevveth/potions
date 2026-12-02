import AppKit
import SwiftUI

/// The floating window that "Keep on screen" opens: the popover's view in a small
/// window that stays above other windows on every Space, so the Potions can stay in
/// sight. The menu-bar popover keeps working as before. There is at most one.
@MainActor
final class FloatingPotionsWindow: NSObject, NSWindowDelegate {
    static let shared = FloatingPotionsWindow()

    /// Whether the window was open, saved so it reopens at the next launch.
    private static let isOpenKey = "floatingWindowOpen"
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
        panel.makeKey()
        if !wasOpen { Task { await store.windowOpened() } }
    }

    /// Reopens the window at launch if it was open when the app last quit.
    func restore(store: ReadingStore) {
        if defaults.bool(forKey: Self.isOpenKey) { show(store: store) }
    }

    /// Closes the window, as its close button does.
    func close() {
        panel?.close()
    }

    /// Closing the window (not quitting the app) clears the saved flag, so the next
    /// launch doesn't reopen it.
    func windowWillClose(_ notification: Notification) {
        defaults.set(false, forKey: Self.isOpenKey)
    }

    private func makePanel(store: ReadingStore) -> NSPanel {
        let panel = NSPanel(
            contentRect: .zero,
            styleMask: [.titled, .closable, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.title = "Potions"
        panel.contentView = NSHostingView(rootView: PopoverView(store: store))
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        // A panel hides when its app isn't active by default, and a menu-bar app
        // almost never is.
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.delegate = self
        panel.setContentSize(panel.contentView?.fittingSize ?? .zero)
        let restored = frameName.map { panel.setFrameUsingName($0) } ?? false
        // A position saved on a display that's gone would leave it out of reach.
        let onAScreen = NSScreen.screens.contains { $0.visibleFrame.intersects(panel.frame) }
        if !restored || !onAScreen { panel.center() }
        if let frameName { panel.setFrameAutosaveName(frameName) }
        return panel
    }
}
