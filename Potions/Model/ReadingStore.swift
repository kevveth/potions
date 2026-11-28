import Foundation
import Observation

/// Holds the latest Reading per Tool, in memory only, and exposes the display model.
@MainActor
@Observable
final class ReadingStore {
    private(set) var displayModel = DisplayModel()

    /// Switching either way drops the current Readings and any running check, so
    /// made-up and real ones never mix. Live checks pause in Demo mode, and start
    /// again as soon as it is switched off.
    var isDemoMode: Bool {
        didSet {
            guard isDemoMode != oldValue else { return }
            readings = [:]
            demoModeSwitches += 1
            runningChecks.values.forEach { $0.cancel() }
            runningChecks = [:]
            demoSource = DemoReadingSource(startedAt: clock())
            tick()
            if !isDemoMode {
                Task { await refresh() }
            }
        }
    }

    private var readings: [Tool: Reading] = [:]
    private var demoSource: DemoReadingSource
    private let liveSources: [any LiveReadingSource]
    /// The CLI paths the user set in settings, which the live sources' locators read.
    private let cliPaths: any CLIPathOverrides
    private let clock: () -> Date
    /// The check running for each Tool. A new request for that Tool waits for it
    /// instead of starting another.
    @ObservationIgnored private var runningChecks: [Tool: Task<Void, Never>] = [:]
    /// Counts switches to or from Demo mode, so a check that was running during one
    /// is discarded.
    @ObservationIgnored private var demoModeSwitches = 0
    @ObservationIgnored private var lastPopoverRefresh: Date?

    init(
        isDemoMode: Bool,
        clock: @escaping () -> Date = { Date() },
        liveSources: [any LiveReadingSource] = [],
        cliPaths: any CLIPathOverrides = SavedCLIPaths()
    ) {
        self.isDemoMode = isDemoMode
        self.clock = clock
        self.liveSources = liveSources
        self.cliPaths = cliPaths
        demoSource = DemoReadingSource(startedAt: clock())
        tick()
    }

    func receive(_ reading: Reading) {
        readings[reading.tool] = reading
        updateDisplay()
    }

    /// Checks each Tool's CLI for a new Reading, all Tools at once, and returns
    /// when they're done. Does nothing in Demo mode.
    func refresh() async {
        guard !isDemoMode else { return }
        await withTaskGroup(of: Void.self) { group in
            for source in liveSources {
                group.addTask { await self.check(source) }
            }
        }
    }

    /// Refreshes, unless the popover last did so less than a minute ago.
    func popoverOpened() async {
        guard !isDemoMode else { return }
        let now = clock()
        if let lastPopoverRefresh, now.timeIntervalSince(lastPopoverRefresh) < 60 { return }
        lastPopoverRefresh = now
        await refresh()
    }

    /// Checks every 5 minutes until the app quits. Call once, at launch.
    func startRefreshing() {
        Task {
            while true {
                await refresh()
                try? await Task.sleep(for: .seconds(300))
            }
        }
    }

    /// Runs one check for the source's Tool, or waits for the one already running.
    private func check(_ source: any LiveReadingSource) async {
        let tool = source.tool
        if let running = runningChecks[tool] {
            return await running.value
        }
        let switches = demoModeSwitches
        let running = Task {
            let result = await source.check()
            guard demoModeSwitches == switches else { return }
            runningChecks[tool] = nil
            apply(result, for: tool)
        }
        runningChecks[tool] = running
        await running.value
    }

    private func apply(_ result: CheckResult, for tool: Tool) {
        switch result {
        case .windows(let windows):
            receive(Reading(tool: tool, windows: windows, takenAt: clock()))
        case .toolUnavailable:
            readings[tool] = nil
            updateDisplay()
        case .failed:
            break
        }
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
