import SwiftUI

@main
struct PotionsApp: App {
    var body: some Scene {
        MenuBarExtra("Potions", systemImage: "flask") {
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .menuBarExtraStyle(.window)
    }
}
