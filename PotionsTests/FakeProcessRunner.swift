import Foundation
import Testing
@testable import Potions

/// A ProcessRunner that starts nothing. It answers JSON-RPC requests, as
/// `codex app-server` does, and control requests, as `claude` in stream-JSON mode
/// does, with scripted replies.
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
    /// Every line the source sent, across launches.
    private(set) var sent: [String] = []
    /// Replies per JSON-RPC method or control request subtype, used in order; the
    /// last one repeats. A reply is one or more lines. A JSON-RPC body such as
    /// `{"result":…}` is given the request's id, and a `control_response` without a
    /// `request_id` is given the request's. Any other line is sent as it is.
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
        await waitUntil { launches.count >= count }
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
        sent.append(line)
        guard let request = Self.object(line) else { return [] }
        let key: String, id: Any
        if let method = request["method"] as? String, let requestID = request["id"] {
            (key, id) = (method, requestID)
        } else if request["type"] as? String == "control_request",
                  let subtype = (request["request"] as? [String: Any])?["subtype"] as? String,
                  let requestID = request["request_id"] {
            (key, id) = (subtype, requestID)
        } else {
            return []
        }
        guard let queue = replies[key], let reply = queue.first else { return [] }
        if queue.count > 1 { replies[key] = Array(queue.dropFirst()) }

        return reply.split(separator: "\n").map { line in
            let line = String(line)
            guard var body = Self.object(line) else { return line }
            if body["type"] as? String == "control_response" {
                guard var response = body["response"] as? [String: Any],
                      response["request_id"] == nil
                else { return line }
                response["request_id"] = id
                body["response"] = response
            } else if body["type"] == nil {
                body["id"] = id
            } else {
                return line
            }
            let data = try! JSONSerialization.data(withJSONObject: body)
            return String(decoding: data, as: UTF8.self)
        }
    }

    private static func object(_ line: String) -> [String: Any]? {
        try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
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

    // Tests using this fake don't use paths set in settings.
    func cliPath(for name: String) -> String? { nil }
    func setCLIPath(_ path: String?, for name: String) -> Bool { false }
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

/// Synthetic lines from `claude` in stream-JSON mode. Made up, never copied from
/// real ones. A `control_response` here has no `request_id`: the fake runner adds
/// the request's.
enum ClaudeReply {
    /// One rate-limit Window. `resetsAt` is ISO 8601.
    struct Limit {
        var utilization: Double
        var resetsAt: String

        var json: String {
            #"{"utilization":\#(utilization),"resets_at":"\#(resetsAt)"}"#
        }
    }

    static func success(_ response: String) -> String {
        #"{"type":"control_response","response":{"subtype":"success","response":\#(response)}}"#
    }

    static func usage(fiveHour: Limit?, sevenDay: Limit?) -> String {
        let fiveHour = fiveHour?.json ?? "null"
        let sevenDay = sevenDay?.json ?? "null"
        return success(#"{"subscription_type":"pro","rate_limits_available":true,"rate_limits":{"five_hour":\#(fiveHour),"seven_day":\#(sevenDay)}}"#)
    }
}
