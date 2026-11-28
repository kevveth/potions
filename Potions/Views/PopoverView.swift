import SwiftUI

/// What opens from the menu bar: every Potion, the appearance switch, CLI paths,
/// Demo mode and Quit.
struct PopoverView: View {
    @Bindable var store: ReadingStore
    /// A preference, so it is remembered between launches.
    @AppStorage("popoverAppearance") private var appearance = PopoverAppearance.system
    /// The wave and bubbles move only while this is true, so the app doesn't
    /// redraw anything in the background.
    @State private var isOpen = false

    var body: some View {
        VStack(spacing: 16) {
            if store.displayModel.potions.isEmpty {
                Text("No Readings yet. Turn on Demo mode to see the Potions.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                HStack(alignment: .top, spacing: 24) {
                    ForEach(Tool.allCases, id: \.self) { tool in
                        if !store.displayModel.hiddenTools.contains(tool) {
                            ToolPotionsView(
                                tool: tool, model: store.displayModel, isAnimated: isOpen
                            )
                        }
                    }
                }
            }

            Divider()

            Picker("Appearance", selection: $appearance) {
                ForEach(PopoverAppearance.allCases, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.segmented)

            // For a CLI Potions can't find on its own. Closed by default.
            DisclosureGroup("CLI paths") {
                CLIPathsView(store: store).padding(.top, 6)
            }

            HStack {
                Toggle("Demo mode", isOn: $store.isDemoMode)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 360)
        .trackingWhetherOnScreen($isOpen)
        // The popover is the app's only window, so setting the app's appearance
        // changes just the popover.
        .onChange(of: appearance, initial: true) {
            NSApplication.shared.appearance = appearance.nsAppearance
        }
        // The popover's window becomes key each time it opens. (`onAppear` can run
        // only the first time.)
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didBecomeKeyNotification)) { _ in
            Task { await store.popoverOpened() }
        }
    }
}

/// One Tool's Potions, the large 5h one in front of the smaller 7d one, with their
/// details underneath.
private struct ToolPotionsView: View {
    let tool: Tool
    let model: DisplayModel
    let isAnimated: Bool

    var body: some View {
        VStack(spacing: 10) {
            Text(tool.name).font(.headline)

            ZStack(alignment: .bottomLeading) {
                // Drawn first, so it sits behind.
                potion(.sevenDay)
                    .frame(width: 50, height: 66)
                    .offset(x: 60, y: -8)
                potion(.fiveHour)
                    .frame(width: 76, height: 100)
            }
            .frame(width: 110, height: 100, alignment: .bottomLeading)

            VStack(spacing: 6) {
                details(.fiveHour)
                details(.sevenDay)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func potion(_ window: Window) -> some View {
        if let potion = model.potion(tool, window) {
            PotionView(
                level: potion.level,
                liquid: tool.liquidColor(isLow: potion.level.isLow),
                // Only the front Potion needs to hide what is behind it.
                backing: window == .fiveHour ? Color(nsColor: .windowBackgroundColor) : .clear,
                isStale: potion.isStale,
                isAnimated: isAnimated
            )
            .accessibilityElement()
            .accessibilityLabel("\(tool.name) \(window.shortName)")
            .accessibilityValue(
                [potion.level.text, potion.refillText, potion.staleText]
                    .compactMap { $0 }
                    .joined(separator: ", ")
            )
        }
    }

    @ViewBuilder
    private func details(_ window: Window) -> some View {
        if let potion = model.potion(tool, window) {
            VStack(spacing: 0) {
                Text("\(window.shortName)  \(potion.level.text)")
                    .font(window == .fiveHour ? .title3.bold() : .body.weight(.medium))
                Text(potion.refillText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let staleText = potion.staleText {
                    Text(staleText)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .monospacedDigit()
        }
    }
}

#Preview {
    PopoverView(store: ReadingStore(isDemoMode: true))
}
