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
    /// The CLI called `name`, such as "claude" or "codex", or nil if it isn't found.
    func locate(_ name: String) async -> LocatedCLI?
    /// The path the user set in settings for the CLI called `name`, if any.
    func cliPath(for name: String) -> String?
    /// Saves a path for the CLI called `name`, or clears it with nil. Returns false,
    /// saving nothing, if the path isn't an executable file.
    func setCLIPath(_ path: String?, for name: String) -> Bool
}

/// The CLI paths the user set in settings, by CLI name.
protocol CLIPathOverrides: Sendable {
    func path(for name: String) -> String?
    func setPath(_ path: String?, for name: String)
}

/// The user's login shell, run to ask where a CLI is.
struct LoginShell: Sendable {
    var shell: URL
    var runner: any ProcessRunner

    /// What the login shell found: the CLI, and the shell's own `PATH`.
    struct Answer: Equatable, Sendable {
        var executable: URL
        var path: [String]
    }

    /// Starts the line that carries the shell's `PATH`.
    private static let pathMarker = "potions-path:"

    /// Asks `$SHELL -lc 'command -v <name>'`, after printing the shell's `PATH`.
    /// The startup files can print text first, so only the last line counts, and
    /// only if it's an absolute path to an executable file. Gives up after 5
    /// seconds.
    func find(_ name: String) async -> Answer? {
        let launch = CLILaunch(
            executable: shell,
            arguments: ["-lc", #"printf '\#(Self.pathMarker)%s\n' "$PATH"; command -v \#(name)"#],
            environment: ProcessInfo.processInfo.environment,
            workingDirectory: FileManager.default.homeDirectoryForCurrentUser
        )
        let lines = try? await runner.run(launch, timeout: .seconds(5)) { session in
            var lines: [String] = []
            while let line = try await session.nextLine() {
                lines.append(line)
            }
            return lines
        }
        guard let lines, let last = lines.last, last.hasPrefix("/") else { return nil }
        let executable = URL(filePath: last)
        guard CLILocator.isExecutableFile(executable) else { return nil }
        // fish prints its PATH list one folder per line.
        let path = lines
            .filter { $0.hasPrefix(Self.pathMarker) }
            .flatMap { $0.dropFirst(Self.pathMarker.count).split(separator: ":").map(String.init) }
        return Answer(executable: executable, path: path)
    }
}

/// Finds a CLI for an app launched from Finder or at login, which doesn't get the
/// shell's `PATH`. Tries a path set in settings, then the usual install locations,
/// then the user's login shell.
struct CLILocator: CLILocating {
    var overrides: any CLIPathOverrides
    var folders: [URL] = CLILocator.usualFolders
    /// Asked last. Nil skips it.
    var loginShell: LoginShell?

    static let usualFolders = [
        URL(filePath: "/opt/homebrew/bin"),
        URL(filePath: "/usr/local/bin"),
        FileManager.default.homeDirectoryForCurrentUser.appending(path: ".local/bin"),
    ]

    func cliPath(for name: String) -> String? {
        overrides.path(for: name)
    }

    func setCLIPath(_ path: String?, for name: String) -> Bool {
        if let path, !Self.isExecutableFile(URL(filePath: path)) { return false }
        overrides.setPath(path, for: name)
        return true
    }

    func locate(_ name: String) async -> LocatedCLI? {
        if let path = overrides.path(for: name), Self.isExecutableFile(URL(filePath: path)) {
            return located(URL(filePath: path))
        }
        for folder in folders {
            let candidate = folder.appending(path: name)
            if Self.isExecutableFile(candidate) {
                return located(candidate)
            }
        }
        if let loginShell, let answer = await loginShell.find(name) {
            return located(answer.executable, shellPath: answer.path)
        }
        return nil
    }

    /// The CLI, run with a `PATH` of its own folder, the usual locations, and the
    /// login shell's `PATH` if it was asked.
    private func located(_ executable: URL, shellPath: [String] = []) -> LocatedCLI {
        let folders = [executable.deletingLastPathComponent().path]
            + self.folders.map(\.path) + ["/usr/bin", "/bin"] + shellPath
        var path: [String] = []
        for folder in folders where !path.contains(folder) {
            path.append(folder)
        }
        return LocatedCLI(executable: executable, path: path.joined(separator: ":"))
    }

    /// An executable file, not a folder.
    static func isExecutableFile(_ url: URL) -> Bool {
        var isFolder: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder)
            && !isFolder.boolValue
            && FileManager.default.isExecutableFile(atPath: url.path)
    }
}
