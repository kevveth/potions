import Foundation
@testable import Potions

/// A ProcessRunner that starts nothing. It answers JSON-RPC requests, as
/// `codex app-server` does, with scripted replies.
actor FakeProcessRunner: ProcessRunner {
    enum Behaviour {
        case answers
        /// As if the CLI isn't executable.
        case cannotStart
        /// As if the CLI never answered within the timeout.
        case timesOut
    }

    /// Every launch asked for, including ones that failed.
    private(set) var launches: [CLILaunch] = []
    private var behaviour: Behaviour
    /// Reply bodies per method, used in order; the last one repeats. A body is a
    /// JSON object such as `{"result":…}`, given the request's id when sent. Any
    /// other text is sent as it is.
    private var replies: [String: [String]]
    private var holdsNextLaunch = false
    private var heldLaunch: CheckedContinuation<Void, Never>?

    init(_ behaviour: Behaviour = .answers, replies: [String: [String]] = [:]) {
        self.behaviour = behaviour
        self.replies = replies
    }

    /// How later launches go.
    func setBehaviour(_ behaviour: Behaviour) {
        self.behaviour = behaviour
    }

    /// Delays the next launch's replies until `releaseHeldLaunch()`, like a slow
    /// CLI. Later launches answer at once.
    func holdNextLaunch() {
        holdsNextLaunch = true
    }

    func releaseHeldLaunch() {
        heldLaunch?.resume()
        heldLaunch = nil
    }

    /// Waits until at least `count` launches have been asked for.
    func waitForLaunches(_ count: Int) async {
        while launches.count < count {
            await Task.yield()
        }
    }

    func run<Result: Sendable>(
        _ launch: CLILaunch,
        timeout: Duration,
        exchange: @escaping @Sendable (any CLISession) async throws -> Result
    ) async throws -> Result {
        launches.append(launch)
        switch behaviour {
        case .cannotStart: throw ProcessRunnerError.couldNotStart
        case .timesOut: throw ProcessRunnerError.timedOut
        case .answers: break
        }
        if holdsNextLaunch {
            holdsNextLaunch = false
            await withCheckedContinuation { heldLaunch = $0 }
        }
        return try await exchange(FakeSession(runner: self))
    }

    /// The reply lines for one line the source sent.
    fileprivate func answer(_ line: String) -> [String] {
        guard let request = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              let method = request["method"] as? String,
              let id = request["id"],
              let queue = replies[method], let body = queue.first
        else { return [] }
        if queue.count > 1 { replies[method] = Array(queue.dropFirst()) }

        guard var reply = try? JSONSerialization.jsonObject(with: Data(body.utf8)) as? [String: Any]
        else { return [body] }
        reply["id"] = id
        let data = try! JSONSerialization.data(withJSONObject: reply)
        return [String(decoding: data, as: UTF8.self)]
    }
}

private actor FakeSession: CLISession {
    let runner: FakeProcessRunner
    private var output: [String] = []

    init(runner: FakeProcessRunner) {
        self.runner = runner
    }

    func send(_ line: String) async throws {
        output += await runner.answer(line)
    }

    /// Nil, like a closed output, once every reply has been read.
    func nextLine() async throws -> String? {
        output.isEmpty ? nil : output.removeFirst()
    }
}

/// Finds the CLI at a made-up path, or doesn't find it.
struct FakeCLILocator: CLILocating {
    var finds = true

    func locate(_ name: String) async -> LocatedCLI? {
        guard finds else { return nil }
        return LocatedCLI(executable: URL(filePath: "/fake/bin/\(name)"), path: "/fake/bin")
    }
}

/// Synthetic `codex app-server` reply bodies. Made up, never copied from real ones.
enum CodexReply {
    static let initialized = #"{"result":{"userAgent":"fake-codex/0.0","platformOs":"macos"}}"#

    /// One rate-limit Window. Times are epoch seconds.
    struct Limit {
        var usedPercent: Double
        var windowDurationMins: Int
        var resetsAt: Int

        var json: String {
            #"{"usedPercent":\#(usedPercent),"windowDurationMins":\#(windowDurationMins),"resetsAt":\#(resetsAt)}"#
        }
    }

    static func rateLimits(primary: Limit?, secondary: Limit?) -> String {
        let primary = primary?.json ?? "null"
        let secondary = secondary?.json ?? "null"
        return #"{"result":{"rateLimits":{"limitId":"codex","primary":\#(primary),"secondary":\#(secondary),"planType":"plus"}}}"#
    }

    /// What `codex app-server` can answer right after it starts.
    static let empty = #"{"result":{}}"#

    static let notSignedIn = #"{"error":{"code":-32600,"message":"codex account authentication required to read rate limits"}}"#
}
