import SwiftUI

@main
struct PotionsApp: App {
    @State private var store: ReadingStore

    init() {
        // Starts in Demo mode while only Codex has live Readings; switch it off in
        // the popover to see them.
        let store = ReadingStore(isDemoMode: true, liveSources: Self.liveSources)
        store.startTicking()
        store.startRefreshing()
        store.startUpdatingDisplay()
        _store = State(initialValue: store)
    }

    /// None while the app is only hosting the tests, which must never run a real CLI.
    private static var liveSources: [any LiveReadingSource] {
        if ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil { return [] }
        return [CodexReadingSource(locator: CLILocator(), runner: SystemProcessRunner())]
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
