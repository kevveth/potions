import SwiftUI

@main
struct PotionsApp: App {
    @State private var store: ReadingStore

    init() {
        // Starts with live Readings now that both Tools have them.
        let store = ReadingStore(
            isDemoMode: false, liveSources: Self.liveSources,
            // In memory only while hosting the tests, so they never change the choice.
            shownTools: SavedShownTools(defaults: Self.isTesting ? nil : .standard)
        )
        store.start()
        _store = State(initialValue: store)
        // Compiles the Potion shaders now, so the first popover opens without a pause.
        if !Self.isTesting {
            Task.detached(priority: .userInitiated) { _ = PotionRenderer.shared }
        }
        // After launch finishes, so AppKit is ready for a window. Not while hosting
        // the tests, which make their own.
        if !Self.isTesting {
            DispatchQueue.main.async { FloatingPotionsWindow.shared.restore(store: store) }
        }
    }

    private static var isTesting: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    /// None while the app is only hosting the tests, which must never run a real CLI.
    private static var liveSources: [any LiveReadingSource] {
        if isTesting { return [] }
        let runner = SystemProcessRunner()
        let shell = ProcessInfo.processInfo.environment["SHELL"] ?? "/bin/zsh"
        let locator = CLILocator(
            overrides: SavedCLIPaths(),
            loginShell: LoginShell(shell: URL(filePath: shell), runner: runner)
        )
        return [
            ClaudeReadingSource(locator: locator, runner: runner),
            CodexReadingSource(locator: locator, runner: runner),
        ]
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store) { Task { await store.windowOpened() } }
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}
