import Foundation
import Testing

// Every test wait lives here, so each one has a limit: scripts/check.sh rejects
// `Task.yield()` anywhere else in PotionsTests.

/// Yields to other tasks until `condition` holds. Gives up after 10 real seconds and
/// records an issue, so a wrong expectation fails instead of hanging. Real time is
/// only the limit, never what a test measures.
func waitUntil(
    isolation: isolated (any Actor)? = #isolation,
    sourceLocation: SourceLocation = #_sourceLocation,
    _ condition: () -> Bool
) async {
    let deadline = ContinuousClock.now + .seconds(10)
    while !condition() {
        guard ContinuousClock.now < deadline else {
            Issue.record("Timed out after 10 seconds", sourceLocation: sourceLocation)
            return
        }
        await Task.yield()
    }
}

/// Lets tasks already started run up to their next wait, before checking that
/// something did not happen or releasing a held step. Prefer `waitUntil` whenever
/// there is something to wait for.
func letOtherTasksRun(isolation: isolated (any Actor)? = #isolation) async {
    for _ in 0..<100 { await Task.yield() }
}

extension FakeProcessRunner {
    /// Waits until at least `count` launches have been asked for.
    func waitForLaunches(_ count: Int) async {
        await waitUntil { launches.count >= count }
    }
}
