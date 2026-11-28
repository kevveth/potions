import SwiftUI

@main
struct PotionsApp: App {
    @State private var store: ReadingStore

    init() {
        // Demo mode is the only source of Readings so far.
        let store = ReadingStore(isDemoMode: true)
        store.startTicking()
        store.startUpdatingDisplay()
        _store = State(initialValue: store)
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
