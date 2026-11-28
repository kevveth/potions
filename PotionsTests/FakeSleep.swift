import Foundation
import Testing

/// A stand-in for `Task.sleep` that records each Duration asked for and suspends
/// until the test releases it. Throws `CancellationError` if its task is cancelled.
actor FakeSleep {
    private var pending: [(id: UUID, duration: Duration, wake: CheckedContinuation<Void, Error>)] = []

    /// Durations of the sleeps now waiting, longest last.
    var pendingDurations: [Duration] {
        pending.map(\.duration).sorted()
    }

    func sleep(_ duration: Duration) async throws {
        try Task.checkCancellation()
        let id = UUID()
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { wake in
                pending.append((id, duration, wake))
            }
        } onCancel: {
            Task { await self.cancel(id) }
        }
    }

    private func cancel(_ id: UUID) {
        guard let index = pending.firstIndex(where: { $0.id == id }) else { return }
        pending.remove(at: index).wake.resume(throwing: CancellationError())
    }

    /// Lets the oldest sleep of that Duration return.
    func release(_ duration: Duration) {
        guard let index = pending.firstIndex(where: { $0.duration == duration }) else {
            Issue.record("No sleep of \(duration) is waiting")
            return
        }
        pending.remove(at: index).wake.resume()
    }

    /// Waits until exactly these sleeps are waiting, in any order.
    func waitForPending(_ durations: [Duration]) async {
        // Gives up after 10 real seconds, so a wrong expectation fails instead of hanging.
        let deadline = ContinuousClock.now + .seconds(10)
        while pendingDurations != durations.sorted(), ContinuousClock.now < deadline {
            await Task.yield()
        }
        #expect(pendingDurations == durations.sorted())
    }
}
