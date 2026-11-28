// Draws the app's views offscreen to PNGs, in light and dark, so they can be
// checked without opening the menu bar. Run through scripts/render-views.sh.
import SwiftUI

@MainActor func snapshot<V: View>(_ view: V, dark: Bool, to path: String) {
    let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
    let window = NSWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    window.setContentSize(host.fittingSize)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date() + 0.3)
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print(path)
}

/// Claude Low and Codex not, so all four menu-bar colours appear across the images.
@MainActor func lowStore() -> ReadingStore {
    let store = ReadingStore(isDemoMode: false)
    for (tool, used) in [(Tool.claude, 85.0), (.codex, 40)] {
        store.receive(Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: used, resetsAt: Date() + 2 * 3600 + 14 * 60),
            .sevenDay: WindowReading(percentUsed: used / 2, resetsAt: Date() + 3 * 86_400 + 4 * 3600),
        ], takenAt: Date()))
    }
    return store
}

MainActor.assumeIsolated {
    _ = NSApplication.shared
    let dir = CommandLine.arguments[1]
    var now = Date(timeIntervalSince1970: 1_000_000)
    let demo = ReadingStore(isDemoMode: true, clock: { now })
    now += 4
    demo.tick()
    let low = lowStore()
    let empty = ReadingStore(isDemoMode: false)

    for dark in [false, true] {
        let name = dark ? "dark" : "light"
        snapshot(PopoverView(store: demo), dark: dark, to: "\(dir)/popover-demo-\(name).png")
        snapshot(PopoverView(store: low), dark: dark, to: "\(dir)/popover-low-\(name).png")
        snapshot(PopoverView(store: empty), dark: dark, to: "\(dir)/popover-empty-\(name).png")
        // Demo, Low and no Readings side by side. The image picks its light- or
        // dark-bar version from this appearance, as it does from the real menu bar.
        let bars = HStack(spacing: 30) {
            MenuBarLabel(store: demo)
            MenuBarLabel(store: low)
            MenuBarLabel(store: empty)
        }
        .padding(.horizontal, 12)
        .frame(height: 24)
        snapshot(bars, dark: dark, to: "\(dir)/menubar-\(name).png")
    }
}
