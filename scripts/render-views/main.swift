// Draws the app's views offscreen to PNGs, in light and dark, so they can be
// checked without opening the menu bar. Run through scripts/render-views.sh.
import SwiftUI

/// Draws as on a Retina display, so text is sharp from a Mac without one too.
final class RetinaWindow: NSWindow {
    override var backingScaleFactor: CGFloat { 2 }
}

@MainActor func snapshot<V: View>(_ view: V, dark: Bool, to path: String) {
    let host = NSHostingView(rootView: view.background(Color(nsColor: .windowBackgroundColor)))
    let window = RetinaWindow(contentRect: .zero, styleMask: .borderless, backing: .buffered, defer: false)
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    window.setContentSize(host.fittingSize)
    host.layoutSubtreeIfNeeded()
    RunLoop.main.run(until: Date() + 0.3)
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(host.bounds.width * 2), pixelsHigh: Int(host.bounds.height * 2),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = host.bounds.size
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

/// Codex on a plan with no 5h limit, such as ChatGPT Pro: only a 7d Window.
@MainActor func weeklyStore() -> ReadingStore {
    let store = ReadingStore(isDemoMode: false)
    store.receive(Reading(tool: .codex, windows: [
        .sevenDay: WindowReading(percentUsed: 30, resetsAt: Date() + 3 * 86_400),
    ], takenAt: Date()))
    return store
}

/// One style's Potions at popover size: each Tool's 5h and 7d ones full, half used, Low,
/// Stale and empty, then each effect, and every colour preset.
@MainActor func potionStates(_ style: PotionStyle) -> some View {
    let states: [(Level, Bool)] = [
        (.full, false), (Level(percent: 55), false), (Level(percent: 12), false),
        (Level(percent: 60), true), (.empty, false),
    ]
    return VStack(spacing: 24) {
        ForEach(Tool.allCases, id: \.self) { tool in
            ForEach(Window.allCases, id: \.self) { window in
                HStack(spacing: 36) {
                    ForEach(states.indices, id: \.self) { index in
                        PotionView(
                            level: states[index].0, window: window, color: tool.defaultColor,
                            style: style, isStale: states[index].1
                        )
                        .frame(width: 76, height: 100)
                    }
                }
            }
        }
        HStack(spacing: 36) {
            ForEach(style.effects, id: \.self) { effect in
                PotionView(level: Level(percent: 80), color: .amber, style: style, effect: effect)
                    .frame(width: 76, height: 100)
            }
        }
        HStack(spacing: 20) {
            ForEach(PotionColor.allCases, id: \.self) { color in
                PotionView(level: Level(percent: 70), color: color, style: style)
                    .frame(width: 76, height: 100)
            }
        }
    }
    .padding(30)
}

/// These stores' menu-bar items side by side. The image picks its light- or dark-bar
/// version from the window's appearance, as it does from the real menu bar.
@MainActor func menuBar(_ stores: [ReadingStore]) -> some View {
    HStack(spacing: 30) {
        ForEach(stores.indices, id: \.self) { MenuBarLabel(store: stores[$0]) }
    }
    .padding(.horizontal, 12)
    .frame(height: 24)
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
    let weekly = weeklyStore()

    for dark in [false, true] {
        let name = dark ? "dark" : "light"
        for style in PotionStyle.allCases {
            // For this run only: arguments aren't saved, and win over saved preferences.
            UserDefaults.standard.setVolatileDomain(
                [PotionStyle.preferenceKey: style.rawValue], forName: UserDefaults.argumentDomain
            )
            let look = "\(style.rawValue)-\(name)"
            snapshot(PopoverView(store: demo), dark: dark, to: "\(dir)/popover-demo-\(look).png")
            snapshot(PopoverView(store: low), dark: dark, to: "\(dir)/popover-low-\(look).png")
            snapshot(PopoverView(store: stale), dark: dark, to: "\(dir)/popover-stale-\(look).png")
            snapshot(PopoverView(store: weekly), dark: dark, to: "\(dir)/popover-weekly-\(look).png")
            snapshot(FloatingPotionsView(store: demo), dark: dark, to: "\(dir)/floating-\(look).png")
            snapshot(
                FloatingPotionsView(store: low, showsLevels: true), dark: dark,
                to: "\(dir)/floating-levels-\(look).png"
            )
            snapshot(potionStates(style), dark: dark, to: "\(dir)/potions-\(look).png")
            snapshot(menuBar([demo, low, empty, stale, weekly]), dark: dark, to: "\(dir)/menubar-\(look).png")
        }
        snapshot(PopoverView(store: checking), dark: dark, to: "\(dir)/popover-checking-\(name).png")
        snapshot(FloatingPotionsView(store: checking), dark: dark, to: "\(dir)/floating-checking-\(name).png")
        snapshot(PopoverView(store: empty), dark: dark, to: "\(dir)/popover-empty-\(name).png")
    }
}

await renderViews()
