import Foundation
import Testing

/// An empty preferences suite of its own for one test, since tests run in parallel
/// and must never touch the app's real preferences.
func freshDefaults(for test: String) throws -> UserDefaults {
    let suite = "\(test)-\(UUID().uuidString)"
    let defaults = try #require(UserDefaults(suiteName: suite))
    defaults.removePersistentDomain(forName: suite)
    return defaults
}
