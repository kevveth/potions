import SwiftUI

@main
struct PotionsApp: App {
    @State private var store: ReadingStore

    init() {
        // Starts with live Readings now that both Tools have them.
        let store = ReadingStore(isDemoMode: false, liveSources: Self.liveSources)
        store.startTicking()
        store.startRefreshing()
        store.startUpdatingDisplay()
        _store = State(initialValue: store)
    }

    /// None while the app is only hosting the tests, which must never run a real CLI.
    private static var liveSources: [any LiveReadingSource] {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return [] }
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
            PopoverView(store: store)
        } label: {
            MenuBarLabel(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}
