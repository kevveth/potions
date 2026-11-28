import Foundation

/// Gets a Codex Reading by running the user's `codex app-server` and calling
/// `account/rateLimits/read` over JSON-RPC. Uses no tokens.
struct CodexReadingSource: LiveReadingSource {
    let tool = Tool.codex
    var locator: any CLILocating
    var runner: any ProcessRunner
    /// Waits between steps. Tests pass one that returns at once.
    var pause: @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }

    func check() async -> CheckResult {
        guard let codex = await locator.locate("codex") else { return .toolUnavailable }
        let launch = CLILaunch(
            executable: codex.executable,
            arguments: ["-s", "read-only", "-a", "never", "app-server"],
            environment: codex.environment,
            // Any folder that isn't a project, so no project settings apply.
            workingDirectory: FileManager.default.temporaryDirectory
        )
        do {
            return try await runner.run(launch, timeout: .seconds(15)) { session in
                try await exchange(with: session)
            }
        } catch ProcessRunnerError.couldNotStart {
            return .toolUnavailable
        } catch {
            return .failed
        }
    }

    private func exchange(with session: any CLISession) async throws -> CheckResult {
        _ = try await call(1, "initialize", params: #"{"clientInfo":{"name":"potions","title":"Potions","version":"1.0"}}"#, on: session)
        try await session.send(#"{"jsonrpc":"2.0","method":"initialized"}"#)
        // Asking straight away can return empty data.
        try await pause(.seconds(1))

        var result = try await readRateLimits(id: 2, on: session)
        if result == .failed {
            // It can come back empty right after startup, so ask once more.
            try await pause(.seconds(1))
            result = try await readRateLimits(id: 3, on: session)
        }
        return result
    }

    private func readRateLimits(id: Int, on session: any CLISession) async throws -> CheckResult {
        let reply = try await call(id, "account/rateLimits/read", on: session)
        if reply.isNotSignedIn { return .toolUnavailable }
        let windows = reply.result?.rateLimits?.windows ?? [:]
        return windows.isEmpty ? .failed : .windows(windows)
    }

    /// Sends a request and waits for the reply with the same id.
    private func call(
        _ id: Int, _ method: String, params: String? = nil, on session: any CLISession
    ) async throws -> RPCReply {
        let params = params.map { #","params":\#($0)"# } ?? ""
        try await session.send(#"{"jsonrpc":"2.0","id":\#(id),"method":"\#(method)"\#(params)}"#)
        let line = try await session.reply { line in
            (try? JSONDecoder().decode(RPCReply.self, from: Data(line.utf8)))?.id == id
        }
        return try JSONDecoder().decode(RPCReply.self, from: Data(line.utf8))
    }
}

// MARK: - The parts of the replies Potions reads

private struct RPCReply: Decodable {
    var id: Int?
    var result: Result?
    var error: RPCError?

    struct Result: Decodable {
        var rateLimits: RateLimits?
    }

    struct RPCError: Decodable {
        var code: Int
        var message: String
    }

    /// Codex's answer when there is no ChatGPT login, such as
    /// "codex account authentication required to read rate limits".
    var isNotSignedIn: Bool {
        guard let error else { return false }
        return error.code == -32600 && error.message.contains("authentication required")
    }
}

private struct RateLimits: Decodable {
    var primary: Limit?
    var secondary: Limit?

    struct Limit: Decodable {
        var usedPercent: Double
        var windowDurationMins: Int?
        /// Epoch seconds.
        var resetsAt: Double?
    }

    /// Matched by length, never by slot: `primary` isn't always the 5h Window.
    var windows: [Window: WindowReading] {
        var windows: [Window: WindowReading] = [:]
        for limit in [primary, secondary].compactMap({ $0 }) {
            guard let resetsAt = limit.resetsAt,
                  let window = Window.allCases.first(where: { $0.length == Double(limit.windowDurationMins ?? 0) * 60 })
            else { continue }
            windows[window] = WindowReading(
                percentUsed: limit.usedPercent,
                resetsAt: Date(timeIntervalSince1970: resetsAt)
            )
        }
        return windows
    }
}
