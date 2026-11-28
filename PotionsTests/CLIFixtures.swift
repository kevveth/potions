import Foundation
@testable import Potions

/// A folder of made-up CLIs, deleted when the test ends. The CLIs are empty files,
/// never run: the fake ProcessRunner only records what it was asked to launch.
final class TemporaryFolder: Sendable {
    let root = FileManager.default.temporaryDirectory
        .appending(path: "PotionsTests-\(UUID().uuidString)", directoryHint: .isDirectory)

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    /// A subfolder, created if needed.
    func folder(_ path: String) -> URL {
        let url = root.appending(path: path, directoryHint: .isDirectory)
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    /// An empty file anyone may run.
    @discardableResult
    func executable(_ path: String) -> URL {
        file(path, permissions: 0o755)
    }

    /// An empty file nobody may run.
    @discardableResult
    func file(_ path: String, permissions: Int = 0o644) -> URL {
        let url = root.appending(path: path)
        try! FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        FileManager.default.createFile(
            atPath: url.path, contents: Data(), attributes: [.posixPermissions: permissions]
        )
        return url
    }
}

/// CLI paths set in settings, kept in memory so tests write nothing.
final class InMemoryCLIPaths: CLIPathOverrides, @unchecked Sendable {
    private let lock = NSLock()
    private var paths: [String: String] = [:]

    func path(for name: String) -> String? {
        lock.withLock { paths[name] }
    }

    func setPath(_ path: String?, for name: String) {
        lock.withLock { paths[name] = path }
    }
}

/// A ProcessRunner standing in for the user's login shell: it prints scripted
/// lines and exits, or hangs until the timeout.
actor FakeLoginShell: ProcessRunner {
    private let lines: [String]
    private let hangs: Bool
    /// Every launch asked for, with its timeout.
    private(set) var launches: [(launch: CLILaunch, timeout: Duration)] = []

    init(prints lines: [String]) {
        self.lines = lines
        hangs = false
    }

    /// A shell whose startup files never finish.
    init(hangs: Bool) {
        lines = []
        self.hangs = hangs
    }

    func run<Result: Sendable>(
        _ launch: CLILaunch,
        timeout: Duration,
        exchange: @escaping @Sendable (any CLISession) async throws -> Result
    ) async throws -> Result {
        launches.append((launch, timeout))
        if hangs { throw ProcessRunnerError.timedOut }
        return try await exchange(PrintedLines(lines))
    }
}

/// Output that is already written: each line once, then a closed output.
private actor PrintedLines: CLISession {
    private var lines: [String]

    init(_ lines: [String]) {
        self.lines = lines
    }

    func send(_ line: String) async throws {}

    func nextLine() async throws -> String? {
        lines.isEmpty ? nil : lines.removeFirst()
    }
}
