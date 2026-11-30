// Records the popover in Demo mode, light and dark, as PNG frames.
// Run through scripts/record-demo.sh.
import SwiftUI

/// Potions animate only while their window is visible, so this one always says it is.
final class VisibleWindow: NSWindow {
    override var occlusionState: NSWindow.OcclusionState { .visible }
}

@MainActor func makeWindow(_ view: some View, dark: Bool) -> NSView {
    let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
    let window = VisibleWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    window.setContentSize(host.fittingSize)
    // On screen too, or SwiftUI doesn't advance the animations.
    window.level = .statusBar
    window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    window.orderFrontRegardless()
    return host
}

@MainActor func save(_ host: NSView, to path: String) {
    let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
    host.cacheDisplay(in: host.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

@MainActor func record() async {
    let app = NSApplication.shared
    app.setActivationPolicy(.accessory)
    let dir = CommandLine.arguments[1]
    let fps = 15.0
    let seconds = 12.0

    // Skip ahead so Codex's 5h Potion is Low and refills about 9 seconds in.
    var skip: TimeInterval = 0
    let store = ReadingStore(isDemoMode: true, clock: { Date() + skip })
    skip = 22
    store.tick()
    store.start()

    let light = makeWindow(PopoverView(store: store), dark: false)
    let dark = makeWindow(PopoverView(store: store), dark: true)
    // Let the windows report they're visible and the first Level animation settle.
    try? await Task.sleep(for: .seconds(1.5))

    let start = Date()
    for frame in 0..<Int(fps * seconds) {
        let name = String(format: "%04d.png", frame)
        save(light, to: "\(dir)/light-\(name)")
        save(dark, to: "\(dir)/dark-\(name)")
        let next = start + Double(frame + 1) / fps
        try? await Task.sleep(for: .seconds(max(0, next.timeIntervalSinceNow)))
    }
    print("\(Int(fps * seconds)) frames at \(Int(fps)) fps in \(dir)")
}

await record()
