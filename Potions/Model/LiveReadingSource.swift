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
    func check() async -> CheckResult
}
