import Foundation

/// How to start a CLI: the program, its arguments, its environment and the folder
/// it runs in.
struct CLILaunch: Equatable, Sendable {
    var executable: URL
    var arguments: [String]
    var environment: [String: String]
    var workingDirectory: URL
}

/// A running CLI that speaks newline-delimited JSON on stdin and stdout.
protocol CLISession: Sendable {
    /// Writes one line of JSON to the CLI's stdin. The newline is added here.
    func send(_ line: String) async throws
    /// The next line the CLI writes to stdout, or nil once it closes its output.
    func nextLine() async throws -> String?
}

enum ProcessRunnerError: Error, Equatable {
    /// The CLI couldn't be started, for example because it isn't executable.
    case couldNotStart
    /// The exchange took longer than the timeout.
    case timedOut
    /// The CLI closed its output before sending the expected reply.
    case endedEarly
}

/// Starts a CLI and exchanges JSON lines with it. Faked in tests, so they never run
/// a real CLI.
protocol ProcessRunner: Sendable {
    /// Starts the CLI, runs `exchange` with it, and stops it afterwards, whether the
    /// exchange succeeds, fails, times out or is cancelled.
    /// - Throws: `ProcessRunnerError.couldNotStart` if the CLI can't run, and
    ///   `.timedOut` if `exchange` takes longer than `timeout`.
    func run<Result: Sendable>(
        _ launch: CLILaunch,
        timeout: Duration,
        exchange: @escaping @Sendable (any CLISession) async throws -> Result
    ) async throws -> Result
}

extension CLISession {
    /// Reads lines, skipping any others (such as notifications), until one that
    /// `isReply` accepts.
    /// - Throws: `ProcessRunnerError.endedEarly` if the output closes first.
    func reply(where isReply: (String) -> Bool) async throws -> String {
        while let line = try await nextLine() {
            if isReply(line) { return line }
        }
        throw ProcessRunnerError.endedEarly
    }
}
