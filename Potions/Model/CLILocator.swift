import Foundation

/// A CLI that was found, and the `PATH` to run it with.
struct LocatedCLI: Equatable, Sendable {
    var executable: URL
    /// The CLI's own folder, then the usual locations, so a CLI that is a script
    /// starting `#!/usr/bin/env node` can find `node`.
    var path: String

    /// The app's environment with `PATH` replaced, so the CLI keeps `HOME` and the
    /// rest it needs to find the user's login.
    var environment: [String: String] {
        var environment = ProcessInfo.processInfo.environment
        environment["PATH"] = path
        return environment
    }
}

/// Finds a Tool's CLI. Faked in tests.
protocol CLILocating: Sendable {
    func locate(_ name: String) -> LocatedCLI?
}

/// Looks for a CLI in the usual install locations, because an app launched from
/// Finder doesn't get the shell's `PATH`. The login-shell lookup and the path
/// override come later (#4).
struct CLILocator: CLILocating {
    var folders: [URL] = CLILocator.usualFolders

    static let usualFolders = [
        URL(filePath: "/opt/homebrew/bin"),
        URL(filePath: "/usr/local/bin"),
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin"),
    ]

    func locate(_ name: String) -> LocatedCLI? {
        for folder in folders {
            let candidate = folder.appending(path: name)
            if Self.isExecutableFile(candidate) {
                let folders = [folder] + self.folders.filter { $0 != folder }
                return LocatedCLI(
                    executable: candidate,
                    path: (folders.map(\.path) + ["/usr/bin", "/bin"]).joined(separator: ":")
                )
            }
        }
        return nil
    }

    /// An executable file, not a folder.
    private static func isExecutableFile(_ url: URL) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            && !isFolder.boolValue
            && FileManager.default.isExecutableFile(atPath: url.path)
    }
}
