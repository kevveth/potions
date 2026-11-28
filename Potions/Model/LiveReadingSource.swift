import Foundation

/// What one check of a Tool's CLI found.
enum CheckResult: Equatable, Sendable {
    /// The Tool's current Windows, for a new Reading.
    case windows([Window: WindowReading])
    /// Clear evidence the Tool can't be shown: its CLI isn't found or can't run, or
    /// it reports not being signed in. The Tool is hidden.
    case toolUnavailable
    /// A timeout, crash, or empty or unrecognised reply. The previous Reading stays.
    case failed
}

/// Gets a real Reading for one Tool by running its CLI.
protocol LiveReadingSource: Sendable {
    var tool: Tool { get }
    /// Finds the Tool's CLI, and owns the path the user set for it.
    var locator: any CLILocating { get }
    var runner: any ProcessRunner { get }
    func check() async -> CheckResult
}

extension LiveReadingSource {
    /// Finds the Tool's CLI, runs it in `workingDirectory` and hands the session to
    /// `exchange`. A CLI that isn't found or can't start means the Tool is
    /// unavailable, and any other error is a failed check.
    func run(
        arguments: [String],
        workingDirectory: URL,
        exchange: @escaping @Sendable (any CLISession) async throws -> CheckResult
    ) async -> CheckResult {
        guard let cli = await locator.locate(tool.cliName) else { return .toolUnavailable }
        try? FileManager.default.createDirectory(at: workingDirectory, withIntermediateDirectories: true)
        let launch = CLILaunch(
            executable: cli.executable,
            arguments: arguments,
            environment: cli.environment,
            workingDirectory: workingDirectory
        )
        do {
            return try await runner.run(launch, timeout: .seconds(15), exchange: exchange)
        } catch ProcessRunnerError.couldNotStart {
            return .toolUnavailable
        } catch {
            return .failed
        }
    }
}
