import Foundation
import Observation

/// Holds the latest Reading per Tool, in memory only, and exposes the display model.
@MainActor
@Observable
final class ReadingStore {
    private(set) var displayModel = DisplayModel()

    /// Switching either way drops the current Readings, so made-up and real ones
    /// never mix.
    var isDemoMode: Bool {
        didSet {
            guard isDemoMode != oldValue else { return }
            readings = [:]
            demoSource = DemoReadingSource(startedAt: clock())
            tick()
        }
    }

    private var readings: [Tool: Reading] = [:]
    private var demoSource: DemoReadingSource
    private let clock: () -> Date

    init(isDemoMode: Bool, clock: @escaping () -> Date = { Date() }) {
        self.isDemoMode = isDemoMode
        self.clock = clock
        demoSource = DemoReadingSource(startedAt: clock())
        tick()
    }

    func receive(_ reading: Reading) {
        readings[reading.tool] = reading
        updateDisplay()
    }

    /// One step of the app's timer: takes new made-up Readings in Demo mode, then
    /// recomputes the display model.
    func tick() {
        if isDemoMode {
            for tool in Tool.allCases {
                readings[tool] = demoSource.reading(for: tool, at: clock())
            }
        }
        updateDisplay()
    }

    /// Recomputes the display model for the current time.
    func updateDisplay() {
        displayModel = DisplayModel(readings: readings, now: clock())
    }

    /// Ticks every 2 seconds until the app quits. Call once, at launch.
    func startTicking() {
        Task {
            while true {
                tick()
                try? await Task.sleep(for: .seconds(2))
            }
        }
    }
}
