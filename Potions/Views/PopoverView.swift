import SwiftUI

/// Shows the Potions or setup steps, with a gear menu for settings and Quit.
struct PopoverView: View {
    @Bindable var store: ReadingStore
    /// Lets the menu-bar host detect opening when macOS reuses its popover window.
    var onBecameVisible: (() -> Void)? = nil
    /// A preference, so it is remembered between launches.
    @AppStorage("popoverAppearance") private var appearance = PopoverAppearance.system
    @AppStorage(PotionEffect.preferenceKey) private var effect = PotionEffect.aurora
    /// The Potions move only while this is true, so the app doesn't
    /// redraw anything in the background.
    @State private var isOnScreen = false
    @State private var launchAtLogin = LaunchAtLogin()
    @State private var invalidCLIChoices: Set<Tool> = []

    var body: some View {
        VStack(spacing: 16) {
            switch store.popoverContent {
            case .setup(let state):
                SetupView(
                    state: state,
                    showTool: { store.setShown(true, for: $0) },
                    chooseCLI: chooseCLI, retry: { Task { await store.refresh() } },
                    tryDemo: { store.isDemoMode = true }
                )
            case .potions(let model):
                HStack(alignment: .top, spacing: 24) {
                    ForEach(Tool.allCases, id: \.self) { tool in
                        if !model.hiddenTools.contains(tool) {
                            ToolPotionsView(
                                tool: tool, model: model, isAnimated: isOnScreen
                            )
                        }
                    }
                }
            }

            settingsMenu.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(16)
        .frame(width: 360)
        .background(alignment: .bottomTrailing) {
            // Keep the shortcut available when the gear menu is closed.
            Button("Quit", action: quit)
                .keyboardShortcut("q")
                .opacity(0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .trackingWhetherOnScreen($isOnScreen)
        // The app's only windows are the popover and the floating window, so setting
        // the app's appearance changes just those.
        .onChange(of: appearance, initial: true) {
            NSApplication.shared.appearance = appearance.nsAppearance
        }
        // The menu-bar host uses visibility because onAppear can run only the first time.
        .onChange(of: isOnScreen) {
            guard isOnScreen else { return }
            launchAtLogin.refresh()
            onBecameVisible?()
        }
    }

    private var settingsMenu: some View {
        Menu {
            Picker("Appearance", selection: $appearance) {
                ForEach(PopoverAppearance.allCases, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.menu)

            Picker("Effect", selection: $effect) {
                ForEach(PotionEffect.allCases, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.menu)

            Menu("Colours") {
                ForEach(Tool.allCases, id: \.self) { tool in
                    PotionColorPicker(tool: tool)
                }
            }

            Button("Keep on screen") { FloatingPotionsWindow.shared.show(store: store) }

            Toggle("Demo mode", isOn: $store.isDemoMode)
            Toggle("Launch at login", isOn: Binding(
                // A closure, not the method reference `launchAtLogin.set`, whose
                // thunk crashes the Swift compiler in Xcode 26.
                get: { launchAtLogin.isOn }, set: { launchAtLogin.set($0) }
            ))
            if let errorText = launchAtLogin.errorText {
                Text(errorText).disabled(true)
            } else if launchAtLogin.needsApproval {
                Text("Approve Potions in System Settings > General > Login Items.").disabled(true)
            }

            Divider()
            ForEach(Tool.allCases, id: \.self) { tool in
                Toggle("Show \(tool.name)", isOn: Binding(
                    get: { store.shownTools.contains(tool) },
                    set: { store.setShown($0, for: tool) }
                ))
            }

            Divider()
            ForEach(Tool.allCases, id: \.self) { tool in
                cliPathMenu(for: tool)
            }

            Divider()
            Button("Quit", action: quit).keyboardShortcut("q")
        } label: {
            Label("Settings", systemImage: "gearshape")
                .labelStyle(.iconOnly)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .menuOrder(.fixed)
        .fixedSize()
    }

    @ViewBuilder
    private func cliPathMenu(for tool: Tool) -> some View {
        if let path = store.cliPath(for: tool) {
            Menu("\(tool.name) CLI (\(path))") {
                Button("Choose…") { chooseCLI(for: tool) }
                Button("Clear") { setCLIPath(nil, for: tool) }
            }
        } else {
            Button("Choose \(tool.name) CLI…") { chooseCLI(for: tool) }
        }
        if invalidCLIChoices.contains(tool) {
            Text("Not an executable file, so not saved.").disabled(true)
        }
    }

    private func chooseCLI(for tool: Tool) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        NSApplication.shared.activate()
        panel.begin { response in
            guard response == .OK, let url = panel.url else { return }
            setCLIPath(url.path, for: tool)
        }
    }

    private func setCLIPath(_ path: String?, for tool: Tool) {
        if store.setCLIPath(path, for: tool) {
            invalidCLIChoices.remove(tool)
        } else {
            invalidCLIChoices.insert(tool)
        }
    }

    private func quit() {
        NSApplication.shared.terminate(nil)
    }
}

/// One Tool's Potions, the large 5h one beside the smaller 7d one, with their details
/// underneath.
private struct ToolPotionsView: View {
    let tool: Tool
    let model: DisplayModel
    let isAnimated: Bool
    @AppStorage private var color: PotionColor
    @AppStorage(PotionEffect.preferenceKey) private var effect = PotionEffect.aurora

    init(tool: Tool, model: DisplayModel, isAnimated: Bool) {
        self.tool = tool
        self.model = model
        self.isAnimated = isAnimated
        _color = AppStorage(colorOf: tool)
    }

    var body: some View {
        VStack(spacing: 10) {
            Text(tool.name).font(.headline)

            // Side by side, since you can see through the glass. The gap leaves room for
            // the 7d Potion's stopper to lie on the ground.
            HStack(alignment: .bottom, spacing: 6) {
                potion(.fiveHour)
                    .frame(width: 76, height: 100)
                potion(.sevenDay)
                    .frame(width: 50, height: 66)
            }
            .frame(height: 100, alignment: .bottom)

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
                color: color,
                effect: effect,
                isStale: potion.isStale,
                isAnimated: isAnimated
            )
            .accessibilityElement()
            .accessibilityLabel(potion.spokenLabel)
            .accessibilityValue(potion.spokenValue)
        }
    }

    @ViewBuilder
    private func details(_ window: Window) -> some View {
        if let potion = model.potion(tool, window) {
            VStack(spacing: 0) {
                Text(potion.headline)
                    .font(window == .fiveHour ? .title3.bold() : .body.weight(.medium))
                Text(potion.windowDetail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let staleText = potion.staleText {
                    Text(staleText)
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            .monospacedDigit()
            .help(potion.refillText)
            .accessibilityHidden(true)
        }
    }
}

/// One Tool's submenu of colour presets, each with a swatch and a checkmark on the
/// chosen one. The choice is saved as a preference.
private struct PotionColorPicker: View {
    let tool: Tool
    @AppStorage private var color: PotionColor

    init(tool: Tool) {
        self.tool = tool
        _color = AppStorage(colorOf: tool)
    }

    var body: some View {
        Picker(tool.name, selection: $color) {
            ForEach(PotionColor.allCases, id: \.self) { preset in
                Label { Text(preset.title) } icon: { Image(nsImage: preset.swatch) }
                    .tag(preset)
            }
        }
        .pickerStyle(.menu)
    }
}

#Preview {
    PopoverView(store: ReadingStore(isDemoMode: true))
}
