import Foundation

/// What prevented a Tool from supplying a new Reading. A `.failed` check keeps the
/// previous Reading; every other problem is clear evidence the Tool can't be shown,
/// so the Tool is hidden.
enum CheckProblem: Equatable, Sendable {
    /// The Tool's CLI isn't found.
    case cliMissing
    /// The CLI is found but can't start.
    case cannotLaunch
    /// The CLI reports not being signed in.
    case signedOut
    /// The CLI reports no usage limits for this account.
    case limitsUnavailable
    /// A timeout, crash, or empty or unrecognised reply. The previous Reading stays.
    case failed
}

/// What one check of a Tool's CLI found.
enum CheckResult: Equatable, Sendable {
    /// The Tool's current Windows, for a new Reading.
    case windows([Window: WindowReading])
    /// Why no Windows came back.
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
