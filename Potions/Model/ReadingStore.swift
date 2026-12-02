import AppKit
import Observation

/// Holds the latest Reading per Tool, in memory only, and exposes the display model.
@MainActor
@Observable
final class ReadingStore {
    /// The complete content decision for the popover at one moment.
    enum PopoverContent: Equatable {
        /// Render the selected Tools' Potions.
        case potions(DisplayModel)
        /// Render setup, including first-check and latest-problem state.
        case setup(SetupState)
    }

    /// The mutually exclusive setup screen outcomes.
    enum SetupState: Equatable {
        /// No Tool is selected.
        case chooseTool
        /// A shown Tool with a live source has yet to answer its first check.
        case checking
        /// There are no Potions or first checks pending. Show the latest problems, if any.
        case problems([Tool: CheckProblem])
    }

    /// What the popover and menu bar show, recomputed whenever a Reading arrives or
    /// time moves on.
    private(set) var displayModel = DisplayModel()

    /// Chooses setup or Potions once, so views do not reconstruct this decision.
    var popoverContent: PopoverContent {
        if !displayModel.potions.isEmpty { return .potions(displayModel) }
        if shownTools.isEmpty { return .setup(.chooseTool) }
        if shownSources.contains(where: { checkProblems[$0.tool] == nil }) {
            return .setup(.checking)
        }
        return .setup(.problems(checkProblems))
    }

    /// Each Tool's problem from its latest answered check. It stays until a new
    /// result replaces it, so a check in progress doesn't hide it. Cleared when a
    /// check returns Windows, and on switching Demo mode.
    private(set) var checkProblems: [Tool: CheckProblem] = [:]

    /// The Tools the user chose to show. A hidden Tool's CLI isn't run, and it has
    /// no Potions, in Demo mode too.
    private(set) var shownTools: Set<Tool>

    /// Switching either way drops the current Readings and any queued or running checks, so
    /// made-up and real ones never mix. Live checks pause in Demo mode, and start
    /// again as soon as it is switched off.
    var isDemoMode: Bool {
        didSet {
            guard isDemoMode != oldValue else { return }
            readings = [:]
            checkProblems = [:]
            Tool.allCases.forEach(discardRunningCheck)
            demoSource = DemoReadingSource(startedAt: clock())
            tick()
            if hasStarted { restartDisplayLoop() }
            if !isDemoMode {
                requestChecks()
            }
        }
    }

    private var readings: [Tool: Reading] = [:]
    private var demoSource: DemoReadingSource
    private let liveSources: [any LiveReadingSource]
    private let savedShownTools: SavedShownTools
    private let clock: () -> Date
    private let calendar: Calendar
    private let locale: Locale
    /// Waits between steps of the loops. Tests pass one they release by hand.
    private let sleep: @Sendable (Duration) async throws -> Void
    /// The current queued or running check for each Tool. A new request reuses it.
    @ObservationIgnored private var runningChecks: [Tool: (id: UUID, task: Task<Void, Never>)] = [:]
    @ObservationIgnored private var lastWindowOpenRefresh: Date?
    /// Whether `start()` has been called, so that switching Demo mode restarts the
    /// display loop only once the app is running its loops.
    @ObservationIgnored private var hasStarted = false
    /// The loop recomputing the display, at the cadence of the current mode.
    @ObservationIgnored private var displayLoop: Task<Void, Never>?

    /// Starts with no Readings, or made-up ones in Demo mode. Tests inject the clock,
    /// calendar, locale, sources, saved Tool choice and sleep. Call `start()` to begin
    /// the loops.
    init(
        isDemoMode: Bool,
        clock: @escaping () -> Date = { Date() },
        calendar: Calendar = .autoupdatingCurrent,
        locale: Locale = .autoupdatingCurrent,
        liveSources: [any LiveReadingSource] = [],
        shownTools: SavedShownTools = SavedShownTools(),
        sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }
    ) {
        self.isDemoMode = isDemoMode
        self.clock = clock
        self.calendar = calendar
        self.locale = locale
        self.liveSources = liveSources
        savedShownTools = shownTools
        self.shownTools = shownTools.load()
        self.sleep = sleep
        demoSource = DemoReadingSource(startedAt: clock())
        tick()
    }

    /// Keeps the Reading as its Tool's latest and updates the display.
    func receive(_ reading: Reading) {
        readings[reading.tool] = reading
        updateDisplay()
    }

    /// Checks each Tool's CLI for a new Reading, all Tools at once, and returns
    /// when they're done. Does nothing in Demo mode.
    func refresh() async {
        for check in requestChecks() { await check.value }
    }

    /// Refreshes when the popover or floating window opens. They share a one-minute throttle.
    func windowOpened() async {
        guard !isDemoMode else { return }
        let now = clock()
        if let lastWindowOpenRefresh, now.timeIntervalSince(lastWindowOpenRefresh) < 60 { return }
        lastWindowOpenRefresh = now
        await refresh()
    }

    /// The CLI path the user set in settings for the Tool, if any.
    func cliPath(for tool: Tool) -> String? {
        // The paths live in the sources' locators, so this key path stands for them.
        // Observation tracks key paths, not values, so a `let` works as the token
        // that setCLIPath's withMutation marks changed.
        access(keyPath: \.liveSources)
        return liveSources.first { $0.tool == tool }?.locator.cliPath(for: tool.cliName)
    }

    /// Saves a CLI path for the Tool, or clears it with nil, then checks the Tool
    /// again, discarding any queued or running check under the old path. Returns false,
    /// saving nothing, if the path isn't an executable file or the Tool has no live
    /// source to check it.
    func setCLIPath(_ path: String?, for tool: Tool) -> Bool {
        guard let source = liveSources.first(where: { $0.tool == tool }) else { return false }
        let saved = withMutation(keyPath: \.liveSources) {
            source.locator.setCLIPath(path, for: tool.cliName)
        }
        guard saved else { return false }
        discardRunningCheck(for: tool)
        requestCheck(source)
        return true
    }

    /// Shows or hides a Tool and saves the choice. Hiding drops its Reading, its
    /// problem and any check still running. Showing checks it at once, unless in
    /// Demo mode, where it gets made-up Readings on the next tick.
    func setShown(_ isShown: Bool, for tool: Tool) {
        guard shownTools.contains(tool) != isShown else { return }
        if isShown {
            shownTools.insert(tool)
        } else {
            shownTools.remove(tool)
            discardRunningCheck(for: tool)
            readings[tool] = nil
            checkProblems[tool] = nil
        }
        savedShownTools.save(shownTools)
        tick()
        if isShown, let source = liveSources.first(where: { $0.tool == tool }) {
            requestCheck(source)
        }
    }

    /// The live sources of the Tools the user chose to show.
    private var shownSources: [any LiveReadingSource] {
        liveSources.filter { shownTools.contains($0.tool) }
    }

    private func discardRunningCheck(for tool: Tool) {
        runningChecks.removeValue(forKey: tool)?.task.cancel()
    }

    /// Requests checks for all shown live Tools synchronously.
    @discardableResult
    private func requestChecks() -> [Task<Void, Never>] {
        liveSources.compactMap(requestCheck)
    }

    /// Queues a check for a shown Tool in live mode, or returns its current check.
    @discardableResult
    private func requestCheck(_ source: any LiveReadingSource) -> Task<Void, Never>? {
        let tool = source.tool
        guard !isDemoMode, shownTools.contains(tool) else { return nil }
        if let running = runningChecks[tool] {
            return running.task
        }
        let id = UUID()
        let running = Task {
            guard self.runningChecks[tool]?.id == id else { return }
            let result = await source.check()
            guard self.runningChecks[tool]?.id == id else { return }
            self.runningChecks[tool] = nil
            apply(result, for: tool)
        }
        runningChecks[tool] = (id, running)
        return running
    }

    private func apply(_ result: CheckResult, for tool: Tool) {
        switch result {
        case .windows(let windows):
            checkProblems[tool] = nil
            receive(Reading(tool: tool, windows: windows, takenAt: clock()))
        case .problem(let problem):
            checkProblems[tool] = problem
            // A failed check isn't evidence, so the previous Reading stays.
            if problem != .failed {
                readings[tool] = nil
                updateDisplay()
            }
        }
    }

    /// Time moved on: takes new made-up Readings in Demo mode, then recomputes the
    /// display model so a Refill or a Reading turning Stale shows without a new Reading.
    func tick() {
        if isDemoMode {
            for tool in shownTools {
                readings[tool] = demoSource.reading(for: tool, at: clock())
            }
        }
        updateDisplay()
    }

    private func updateDisplay() {
        displayModel = DisplayModel(readings: readings, now: clock(), calendar: calendar, locale: locale)
    }

    /// Starts checking every 5 minutes, ticking every 2 seconds in Demo mode or every
    /// minute otherwise, and ticking (with no check) when the Mac wakes. Call once, at
    /// launch. Tests pass their own notification center.
    func start(wakeNotifications: NotificationCenter = NSWorkspace.shared.notificationCenter) {
        hasStarted = true
        // The observation lasts as long as the notification center: for the app's
        // lifetime, so its token isn't kept. Waking only recomputes: no new check.
        _ = wakeNotifications.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        let sleep = sleep
        Task { [weak self] in
            while true {
                await self?.refresh()
                do { try await sleep(.seconds(300)) } catch { return }
                if self == nil { return }
            }
        }
        restartDisplayLoop()
    }

    /// Replaces the display loop with one at the current mode's cadence.
    private func restartDisplayLoop() {
        displayLoop?.cancel()
        let interval: Duration = isDemoMode ? .seconds(2) : .seconds(60)
        let sleep = sleep
        displayLoop = Task { [weak self] in
            while true {
                do { try await sleep(interval) } catch { return }
                guard !Task.isCancelled, let self else { return }
                tick()
            }
        }
    }
}
