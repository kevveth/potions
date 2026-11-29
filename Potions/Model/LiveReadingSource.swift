import Foundation

/// What prevented a Tool from supplying a new Reading.
enum CheckProblem: Equatable, Sendable {
    case cliMissing, cannotLaunch, signedOut, limitsUnavailable, failed
}

/// What one check of a Tool's CLI found.
enum CheckResult: Equatable, Sendable {
    /// The Tool's current Windows, for a new Reading.
    case windows([Window: WindowReading])
    case problem(CheckProblem)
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
        guard let cli = await locator.locate(tool.cliName) else { return .problem(.cliMissing) }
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
            return .problem(.cannotLaunch)
        } catch {
            return .problem(.failed)
        }
    }
}
