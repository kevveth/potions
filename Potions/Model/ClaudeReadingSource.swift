import Foundation

/// Gets a Claude Reading by running the user's `claude` in stream-JSON mode and
/// sending Claude Code's `get_usage` control request. Uses no tokens.
struct ClaudeReadingSource: LiveReadingSource {
    let tool = Tool.claude
    var locator: any CLILocating
    var runner: any ProcessRunner
    /// An empty folder, so there are no project or local settings to load.
    var workingDirectory: URL = ClaudeReadingSource.emptyFolder

    /// A folder of its own inside the app's caches folder, which nothing writes to.
    static var emptyFolder: URL {
        URL.cachesDirectory
            .appending(path: Bundle.main.bundleIdentifier ?? "Potions")
            .appending(path: "claude-check")
    }

    func check() async -> CheckResult {
        let requestID = "potions-\(UUID().uuidString)"
        return await run(
            arguments: [
                "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
                // Keeps checks out of the user's Claude history.
                "--no-session-persistence",
                // Skips the user's settings, so their hooks don't run on every
                // check. `--bare` would also drop the subscription login.
                "--setting-sources", "project,local",
            ],
            workingDirectory: workingDirectory
        ) { session in
            // Returning ends the exchange, and the runner then closes stdin.
            try await session.send(
                #"{"type":"control_request","request_id":"\#(requestID)","request":{"subtype":"get_usage","skip_behaviors":true}}"#
            )
            while let line = try await session.nextLine() {
                if let result = Self.result(of: line, requestID: requestID) { return result }
            }
            return .problem(.failed)
        }
    }

    /// What one stdout line says, or nil for a line that isn't the answer, such as
    /// another message or a reply to a different request.
    private static func result(of line: String, requestID: String) -> CheckResult? {
        guard let message = try? JSONDecoder().decode(StreamMessage.self, from: Data(line.utf8))
        else { return nil }
        switch message.type {
        case "control_response":
            guard let response = message.response, response.request_id == requestID else { return nil }
            if response.subtype == "error" {
                return isNotSignedIn(response.error) ? .problem(.signedOut) : .problem(.failed)
            }
            guard let usage = response.response else { return .problem(.failed) }
            if usage.rate_limits_available == false { return .problem(.limitsUnavailable) }
            let windows = usage.rate_limits?.windows ?? [:]
            // At least one running Window, or the reply says nothing useful.
            return windows.values.contains { $0.resetsAt != nil } ? .windows(windows) : .problem(.failed)
        case "result" where message.is_error == true:
            // Claude gave up before answering, for example with no login.
            return isNotSignedIn(message.result) ? .problem(.signedOut) : .problem(.failed)
        default:
            return nil
        }
    }

    /// Claude Code's "Not logged in · Please run /login" and similar.
    private static func isNotSignedIn(_ text: String?) -> Bool {
        guard let text = text?.lowercased() else { return false }
        return text.contains("not logged in") || text.contains("/login")
    }
}

// MARK: - The parts of the stream-JSON messages Potions reads

private struct StreamMessage: Decodable {
    var type: String
    var response: ControlResponse?
    /// On a `result` message.
    var is_error: Bool?
    var result: String?

    struct ControlResponse: Decodable {
        var subtype: String
        var request_id: String?
        var response: Usage?
        var error: String?
    }
}

private struct Usage: Decodable {
    var rate_limits_available: Bool?
    var rate_limits: RateLimits?

    struct RateLimits: Decodable {
        /// Only the Windows the reply names. Claude names a Window but sends it null,
        /// or without its numbers, while none is running.
        var windows: [Window: WindowReading] = [:]

        private enum CodingKeys: String, CodingKey {
            case five_hour, seven_day
        }

        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            for (window, key) in [(Window.fiveHour, CodingKeys.five_hour), (.sevenDay, .seven_day)] {
                guard container.contains(key) else { continue }
                let limit = try container.decodeIfPresent(Limit.self, forKey: key)
                guard let text = limit?.resets_at else {
                    windows[window] = WindowReading(percentUsed: 0, resetsAt: nil)
                    continue
                }
                // A reset time that can't be read makes the whole reply unrecognised.
                guard let resetsAt = Self.date(text), let utilization = limit?.utilization else {
                    throw DecodingError.dataCorruptedError(
                        forKey: key, in: container, debugDescription: "unreadable Window"
                    )
                }
                windows[window] = WindowReading(percentUsed: utilization, resetsAt: resetsAt)
            }
        }

        /// ISO 8601, with or without fractional seconds, such as
        /// "2030-01-01T05:00:00.123456+00:00".
        private static func date(_ text: String) -> Date? {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = formatter.date(from: text) { return date }
            formatter.formatOptions = [.withInternetDateTime]
            return formatter.date(from: text)
        }
    }

    struct Limit: Decodable {
        /// Percent used, 0 to 100.
        var utilization: Double?
        var resets_at: String?
    }
}
