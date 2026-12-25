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

/// Codex's Reading taken 40 minutes ago, so its Potions are Stale; Claude's is fresh.
@MainActor func staleStore() -> ReadingStore {
    var now = Date(timeIntervalSince1970: 1_000_000)
    let store = ReadingStore(isDemoMode: false, clock: { now })
    for (tool, used) in [(Tool.claude, 30.0), (.codex, 55)] {
        store.receive(Reading(tool: tool, windows: [
            .fiveHour: WindowReading(percentUsed: used, resetsAt: now + 3 * 3600),
            .sevenDay: WindowReading(percentUsed: used / 2, resetsAt: now + 4 * 86_400),
        ], takenAt: tool == .codex ? now - 40 * 60 : now))
    }
    now += 1
    store.tick()
    return store
}

/// Full, Low, Stale and empty Potions at popover size, for each Tool's colour and then
/// each effect, and every colour preset.
@MainActor func potionStates() -> some View {
    let states: [(Level, Bool)] = [
        (.full, false), (Level(percent: 55), false), (Level(percent: 12), false),
        (Level(percent: 60), true), (.empty, false),
    ]
    return VStack(spacing: 24) {
        ForEach(Tool.allCases, id: \.self) { tool in
            HStack(spacing: 36) {
                ForEach(states.indices, id: \.self) { index in
                    PotionView(level: states[index].0, color: tool.defaultColor, isStale: states[index].1)
                        .frame(width: 76, height: 100)
                }
            }
        }
        HStack(spacing: 36) {
            ForEach(PotionEffect.allCases, id: \.self) { effect in
                PotionView(level: Level(percent: 80), color: .amber, effect: effect)
                    .frame(width: 76, height: 100)
            }
        }
        HStack(spacing: 20) {
            ForEach(PotionColor.allCases, id: \.self) { color in
                PotionView(level: Level(percent: 70), color: color)
                    .frame(width: 76, height: 100)
            }
        }
    }
    .padding(30)
}

@MainActor func renderViews() async {
    _ = NSApplication.shared
    let dir = CommandLine.arguments[1]
    var now = Date(timeIntervalSince1970: 1_000_000)
    let demo = ReadingStore(isDemoMode: true, clock: { now })
    now += 4
    demo.tick()
    let low = lowStore()
    let runner = FakeProcessRunner(replies: [
        "initialize": [CodexReply.empty],
        "account/rateLimits/read": [CodexReply.notSignedIn],
    ])
    let sources: [any LiveReadingSource] = [
        ClaudeReadingSource(locator: FakeCLILocator(finds: false), runner: runner),
        CodexReadingSource(locator: FakeCLILocator(), runner: runner, pause: { _ in }),
    ]
    let checking = ReadingStore(isDemoMode: false, liveSources: sources)
    let empty = ReadingStore(isDemoMode: false, liveSources: sources)
    await empty.refresh()
    let stale = staleStore()

    for dark in [false, true] {
        let name = dark ? "dark" : "light"
        snapshot(PopoverView(store: demo), dark: dark, to: "\(dir)/popover-demo-\(name).png")
        snapshot(PopoverView(store: low), dark: dark, to: "\(dir)/popover-low-\(name).png")
        snapshot(PopoverView(store: checking), dark: dark, to: "\(dir)/popover-checking-\(name).png")
        snapshot(PopoverView(store: empty), dark: dark, to: "\(dir)/popover-empty-\(name).png")
        snapshot(PopoverView(store: stale), dark: dark, to: "\(dir)/popover-stale-\(name).png")
        snapshot(potionStates(), dark: dark, to: "\(dir)/potions-\(name).png")
        // Demo, Low, no Readings and Stale Codex side by side. The image picks its light- or
        // dark-bar version from this appearance, as it does from the real menu bar.
        let bars = HStack(spacing: 30) {
            MenuBarLabel(store: demo)
            MenuBarLabel(store: low)
            MenuBarLabel(store: empty)
            MenuBarLabel(store: stale)
        }
        .padding(.horizontal, 12)
        .frame(height: 24)
        snapshot(bars, dark: dark, to: "\(dir)/menubar-\(name).png")
    }
}

await renderViews()
