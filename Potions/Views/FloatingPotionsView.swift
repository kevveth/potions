import SwiftUI

/// What the floating window shows: the Potions and nothing else, on a clear background.
/// Pointing at a Potion shows its Level beneath it.
struct FloatingPotionsView: View {
    /// Clear space round the Potions: room for a stopper to jump, or to lie beside its
    /// Potion, and for a Potion to swing.
    static let margins = EdgeInsets(top: 26, leading: 20, bottom: 4, trailing: 20)

    /// Where the Readings come from.
    let store: ReadingStore
    /// Shows every Level without pointing. For the render script.
    var showsLevels = false
    /// Called with the size the window needs, whenever it changes.
    var onResize: (CGSize) -> Void = { _ in }
    @AppStorage(PotionStyle.preferenceKey) private var style = PotionStyle.standard
    /// The Potions move only while this is true.
    @State private var isOnScreen = false

    var body: some View {
        content
            .fixedSize()
            .trackingWhetherOnScreen($isOnScreen)
            .applyingChosenAppearance()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { onResize($0) }
    }

    @ViewBuilder
    private var content: some View {
        switch store.popoverContent {
        case .potions(let model):
            HStack(spacing: 22) {
                ForEach(Tool.allCases, id: \.self) { tool in
                    if !model.hiddenTools.contains(tool) {
                        HStack(spacing: 10) {
                            ForEach(Window.allCases, id: \.self) { window in
                                if let potion = model.potion(tool, window) {
                                    FloatingPotionView(
                                        potion: potion, style: style, isOnScreen: isOnScreen,
                                        alwaysShowsLevel: showsLevels
                                    )
                                }
                            }
                        }
                    }
                }
            }
            .padding(Self.margins)
        case .setup(let state):
            // Without a word here, the window would be open and invisible.
            Text(message(for: state))
                .font(.callout)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .overlay { WindowDragArea() }
                .padding(8)
        }
    }

    private func message(for state: ReadingStore.SetupState) -> String {
        switch state {
        case .chooseTool: "Choose what to show from the menu bar"
        case .checking: "Checking your limits…"
        case .problems: "Can’t see your limits yet. Click Potions in the menu bar"
        }
    }
}

/// One Potion, with its Level beneath it while the pointer is over the bottle.
private struct FloatingPotionView: View {
    let potion: PotionDisplay
    let style: PotionStyle
    let isOnScreen: Bool
    let alwaysShowsLevel: Bool
    @State private var isPointedAt = false

    /// Smaller than in the popover, since it's always in sight.
    private static let height = 80.0

    var body: some View {
        VStack(spacing: 6) {
            ToolPotionView(
                potion: potion, style: style, isAnimated: isOnScreen, isFloating: true
            )
            .id(style)
            .frame(width: potion.window == .fiveHour ? 61 : 45, height: Self.height)
            .background(PointerReader(isInside: $isPointedAt))

            // Always takes up its space, so nothing moves when it appears.
            Text(potion.level.text)
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .fixedSize()
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                // Readable over whatever is behind the window.
                .background(.regularMaterial, in: Capsule())
                .opacity(isPointedAt || alwaysShowsLevel ? 1 : 0)
                .animation(.easeOut(duration: 0.15), value: isPointedAt)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        // Closing the window under the pointer never reports that the pointer left.
        .onChange(of: isOnScreen) { if !isOnScreen { isPointedAt = false } }
    }
}

/// Reports whether the pointer is over it, even while another app is active, which it
/// nearly always is.
private struct PointerReader: NSViewRepresentable {
    @Binding var isInside: Bool

    func makeNSView(context: Context) -> ReaderView { ReaderView() }

    func updateNSView(_ view: ReaderView, context: Context) {
        view.report = { isInside = $0 }
    }

    final class ReaderView: NSView {
        var report: (Bool) -> Void = { _ in }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            guard trackingAreas.isEmpty else { return }
            addTrackingArea(NSTrackingArea(
                rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                owner: self
            ))
        }

        override func mouseEntered(with event: NSEvent) { report(true) }

        override func mouseExited(with event: NSEvent) { report(false) }
    }
}

/// Drags the window from anywhere on it.
private struct WindowDragArea: NSViewRepresentable {
    func makeNSView(context: Context) -> DragView { DragView() }

    func updateNSView(_ view: DragView, context: Context) {}

    final class DragView: NSView {
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) { window?.performDrag(with: event) }
    }
}

#Preview {
    FloatingPotionsView(store: ReadingStore(isDemoMode: true))
}
