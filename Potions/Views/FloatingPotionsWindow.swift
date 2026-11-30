import AppKit
import SwiftUI

/// The floating window that "Keep on screen" opens: the popover's view in a small
/// window that stays above other windows on every Space, so the Potions can stay in
/// sight. The menu-bar popover keeps working as before. There is at most one.
@MainActor
final class FloatingPotionsWindow: NSObject, NSWindowDelegate {
    static let shared = FloatingPotionsWindow()

    /// Whether the window was open, saved so it reopens at the next launch.
    static let isOpenKey = "floatingWindowOpen"
    private let defaults: UserDefaults
    /// macOS saves the window's position under this name. Nil saves none (tests).
    private let frameName: String?
    private var panel: NSPanel?

    init(defaults: UserDefaults = .standard, frameName: String? = "FloatingPotionsWindow") {
        self.defaults = defaults
        self.frameName = frameName
    }

    /// Whether the window is on screen now.
    var isOpen: Bool { panel?.isVisible ?? false }

    /// How many windows this has made, for tests: never more than one.
    private(set) var windowCount = 0

    /// Opens the window, or brings it forward if it's already open.
    func show(store: ReadingStore) {
        let panel = panel ?? makePanel(store: store)
        self.panel = panel
        defaults.set(true, forKey: Self.isOpenKey)
        panel.orderFrontRegardless()
    }

    /// Reopens the window at launch if it was open when the app last quit.
    func restore(store: ReadingStore) {
        if defaults.bool(forKey: Self.isOpenKey) { show(store: store) }
    }

    /// Closes the window, as its close button does.
    func close() {
        panel?.close()
    }

    func windowWillClose(_ notification: Notification) {
        defaults.set(false, forKey: Self.isOpenKey)
    }

    private func makePanel(store: ReadingStore) -> NSPanel {
        windowCount += 1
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
        if let frameName {
            if !panel.setFrameUsingName(frameName) { panel.center() }
            panel.setFrameAutosaveName(frameName)
        } else {
            panel.center()
        }
        return panel
    }
}
