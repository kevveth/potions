import Foundation

/// The CLI paths the user set in settings, saved in the app's preferences so they
/// are remembered between launches. Only paths are saved, never usage.
struct SavedCLIPaths: CLIPathOverrides {
    func path(for name: String) -> String? {
        UserDefaults.standard.string(forKey: key(name))
    }

    func setPath(_ path: String?, for name: String) {
        UserDefaults.standard.set(path, forKey: key(name))
    }

    private func key(_ name: String) -> String {
        "cliPath.\(name)"
    }
}
