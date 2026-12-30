import Foundation
import Testing
@testable import Potions

/// Live Claude Potions, seen through the ReadingStore display model. A fake
/// ProcessRunner plays `claude` in stream-JSON mode.
///
/// The test clock starts at 1970-01-12T13:46:40Z, so reset times are written
/// relative to that.
@MainActor
struct LiveClaudeTests {
    let clock = TestClock()
    let emptyFolder = URL(filePath: "/fake/caches/claude-check")

    func makeStore(
        _ runner: FakeProcessRunner,
        locator: FakeCLILocator = FakeCLILocator()
    ) -> ReadingStore {
        ReadingStore(isDemoMode: false, clock: { clock.now }, liveSources: [
            ClaudeReadingSource(locator: locator, runner: runner, workingDirectory: emptyFolder),
        ])
    }

    /// Claude answering with the given Windows: 5h resets in an hour, 7d in 200,000 seconds.
    func claude(fiveHourUsed: Double = 60, sevenDayUsed: Double = 36) -> FakeProcessRunner {
        FakeProcessRunner(replies: ["get_usage": [ClaudeReply.usage(
            fiveHour: .init(utilization: fiveHourUsed, resetsAt: "1970-01-12T14:46:40+00:00"),
            sevenDay: .init(utilization: sevenDayUsed, resetsAt: "1970-01-14T21:20:00+00:00")
        )]])
    }

    @Test func showsClaudesLiveLevels() async throws {
        let runner = claude(fiveHourUsed: 60, sevenDayUsed: 85)
        let store = makeStore(runner)

        await store.refresh()

        let fiveHour = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(fiveHour.level.percent == 40)
        #expect(fiveHour.nextRefill == clock.now + 3600)
        let sevenDay = try #require(store.displayModel.potion(.claude, .sevenDay))
        #expect(sevenDay.level.percent == 15)
        #expect(sevenDay.level.isLow)
        #expect(sevenDay.nextRefill == clock.now + 200_000)
        #expect(store.displayModel.hiddenTools == [.codex])
    }

    @Test func runsClaudeWithoutSettingsOrSessionHistory() async throws {
        let runner = claude()
        let store = makeStore(runner)

        await store.refresh()

        let launch = try #require(await runner.launches.first)
        #expect(launch.executable.path == "/fake/bin/claude")
        #expect(launch.arguments == [
            "-p", "--input-format", "stream-json", "--output-format", "stream-json", "--verbose",
            "--no-session-persistence", "--setting-sources", "project,local",
        ])
        #expect(!launch.arguments.contains("--bare"))
        #expect(launch.workingDirectory == emptyFolder)
    }

    @Test func asksOnlyForPlanUsage() async throws {
        let runner = claude()
        let store = makeStore(runner)

        await store.refresh()

        let sent = await runner.sent
        #expect(sent.count == 1)
        let line = try #require(sent.first)
        let request = try #require(
            try JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any]
        )
        #expect(request["type"] as? String == "control_request")
        #expect(request["request_id"] is String)
        let body = try #require(request["request"] as? [String: Any])
        #expect(body["subtype"] as? String == "get_usage")
        #expect(body["skip_behaviors"] as? Bool == true)
    }

    @Test func resetTimesWithFractionalSecondsAreRead() async throws {
        let runner = FakeProcessRunner(replies: ["get_usage": [ClaudeReply.usage(
            fiveHour: .init(utilization: 25, resetsAt: "1970-01-12T14:46:40.123456+00:00"),
            sevenDay: .init(utilization: 10, resetsAt: "1970-01-14T21:20:00.500Z")
        )]])
        let store = makeStore(runner)

        await store.refresh()

        let fiveHour = try #require(store.displayModel.potion(.claude, .fiveHour)?.nextRefill)
        #expect(abs(fiveHour.timeIntervalSince(clock.now) - 3600.1235) < 0.001)
        let sevenDay = try #require(store.displayModel.potion(.claude, .sevenDay)?.nextRefill)
        #expect(abs(sevenDay.timeIntervalSince(clock.now) - 200_000.5) < 0.001)
    }

    /// Claude sends a null 5h Window, or one without its numbers, while none is
    /// running: nothing has been used since the last one ended.
    @Test(arguments: [
        #"{"five_hour":null,"seven_day":{"utilization":30,"resets_at":"1970-01-14T21:20:00+00:00"}}"#,
        #"{"five_hour":{"utilization":null,"resets_at":null},"seven_day":{"utilization":30,"resets_at":"1970-01-14T21:20:00+00:00"}}"#,
        #"{"five_hour":{"utilization":0,"resets_at":null},"seven_day":{"utilization":30,"resets_at":"1970-01-14T21:20:00+00:00"}}"#,
    ])
    func anIdleWindowShowsAFullPotion(rateLimits: String) async throws {
        let runner = FakeProcessRunner(replies: ["get_usage": [ClaudeReply.success(
            #"{"subscription_type":"max","rate_limits_available":true,"rate_limits":\#(rateLimits)}"#
        )]])
        let store = makeStore(runner)

        await store.refresh()

        let fiveHour = try #require(store.displayModel.potion(.claude, .fiveHour))
        #expect(fiveHour.level == .full)
        #expect(fiveHour.nextRefill == nil)
        #expect(fiveHour.refillText == "full")
        // The menu bar shows the lower of the two.
        #expect(store.displayModel.menuBarPotions.first?.window == .sevenDay)
        #expect(try #require(store.displayModel.potion(.claude, .sevenDay)).level.percent == 70)
    }

    /// A Window left out of the reply altogether may mean the reply's format
    /// changed, so it gets no Potion rather than a guessed full one.
    @Test func aWindowLeftOutShowsOnlyTheOther() async throws {
        let runner = FakeProcessRunner(replies: ["get_usage": [ClaudeReply.success(
            #"{"subscription_type":"max","rate_limits_available":true,"rate_limits":{"five_hour":{"utilization":25,"resets_at":"1970-01-12T14:46:40+00:00"}}}"#
        )]])
        let store = makeStore(runner)

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 75)
        #expect(store.displayModel.potion(.claude, .sevenDay) == nil)
        #expect(store.displayModel.hiddenTools == [.codex])
    }

    @Test func otherLinesAndRepliesToOtherRequestsAreSkipped() async throws {
        let runner = FakeProcessRunner(replies: ["get_usage": [[
            #"{"type":"system","subtype":"init","session_id":"fake-session"}"#,
            #"{"type":"control_response","response":{"subtype":"success","request_id":"someone-else","response":{"rate_limits_available":false}}}"#,
            ClaudeReply.usage(
                fiveHour: .init(utilization: 10, resetsAt: "1970-01-12T14:46:40+00:00"),
                sevenDay: nil
            ),
        ].joined(separator: "\n")]])
        let store = makeStore(runner)

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 90)
    }

    // MARK: - Failed checks keep the previous Reading

    /// A first reply of 40% used, then `reply`.
    func claude(thenReplies reply: String) -> FakeProcessRunner {
        FakeProcessRunner(replies: ["get_usage": [
            ClaudeReply.usage(
                fiveHour: .init(utilization: 40, resetsAt: "1970-01-12T14:46:40+00:00"),
                sevenDay: nil
            ),
            reply,
        ]])
    }

    @Test(arguments: [
        "not JSON at all",
        ClaudeReply.success("{}"),
        ClaudeReply.usage(fiveHour: nil, sevenDay: nil),
        ClaudeReply.success(#"{"rate_limits_available":true,"rate_limits":null}"#),
        ClaudeReply.success(#"{"rate_limits_available":true,"rate_limits":{"five_hour":{"utilization":"lots","resets_at":"1970-01-12T14:46:40+00:00"}}}"#),
        ClaudeReply.usage(fiveHour: .init(utilization: 10, resetsAt: "next Tuesday"), sevenDay: nil),
        #"{"type":"control_response","response":{"subtype":"error","error":"get_usage failed"}}"#,
        #"{"type":"result","subtype":"error_during_execution","is_error":true,"result":"Something went wrong"}"#,
        #"{"type":"system","subtype":"init","session_id":"fake-session"}"#,
    ])
    func anUnrecognisedReplyKeepsThePreviousReading(reply: String) async throws {
        let runner = claude(thenReplies: reply)
        let store = makeStore(runner)
        await store.refresh()

        await store.refresh()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 60)
        #expect(await runner.launches.count == 2)
    }

    @Test func aTimeoutKeepsThePreviousReading() async throws {
        let runner = claude(fiveHourUsed: 40)
        let store = makeStore(runner)
        await store.refresh()

        await runner.setBehaviour(.timesOut)
        await store.refresh()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 60)
        #expect(await runner.launches.count == 2)
    }

    // MARK: - Hiding Claude

    @Test func claudeIsHiddenWhenPlanLimitsAreNotAvailable() async {
        let runner = claude(thenReplies: ClaudeReply.success(
            #"{"subscription_type":null,"rate_limits_available":false,"rate_limits":null}"#
        ))
        let store = makeStore(runner)
        await store.refresh()

        await store.refresh()

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    @Test func claudeIsHiddenWhenItIsNotFound() async {
        let runner = claude()
        let store = makeStore(runner, locator: FakeCLILocator(finds: false))

        await store.refresh()

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(await runner.launches.isEmpty)
    }

    @Test func claudeIsHiddenWhenItCannotRun() async {
        let runner = claude()
        let store = makeStore(runner)
        await store.refresh()

        await runner.setBehaviour(.cannotStart)
        await store.refresh()

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    @Test(arguments: [
        #"{"type":"control_response","response":{"subtype":"error","error":"Not logged in · Please run /login"}}"#,
        #"{"type":"result","subtype":"success","is_error":true,"result":"Not logged in · Please run /login"}"#,
    ])
    func claudeIsHiddenWhenItIsNotSignedIn(reply: String) async {
        let runner = claude(thenReplies: reply)
        let store = makeStore(runner)
        await store.refresh()

        await store.refresh()

        #expect(store.displayModel.hiddenTools == [.claude, .codex])
        #expect(store.displayModel.potions.isEmpty)
    }

    // MARK: - Claude and Codex are checked independently

    func makeStore(claude: FakeProcessRunner, codex: FakeProcessRunner) -> ReadingStore {
        ReadingStore(isDemoMode: false, clock: { clock.now }, liveSources: [
            ClaudeReadingSource(locator: FakeCLILocator(), runner: claude, workingDirectory: emptyFolder),
            CodexReadingSource(locator: FakeCLILocator(), runner: codex, pause: { _ in }),
        ])
    }

    /// Codex answering with its 5h Window `usedPercent` used.
    func codex(fiveHourUsed: Double) -> FakeProcessRunner {
        FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [CodexReply.rateLimits(
                primary: .init(usedPercent: fiveHourUsed, windowDurationMins: 300, resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                secondary: nil
            )],
        ])
    }

    @Test(arguments: [FakeProcessRunner.Behaviour.timesOut, .cannotStart])
    func claudeFailingLeavesCodexsPotionsAlone(claudeBehaviour: FakeProcessRunner.Behaviour) async throws {
        let claudeRunner = claude(fiveHourUsed: 40)
        let store = makeStore(claude: claudeRunner, codex: codex(fiveHourUsed: 70))

        await claudeRunner.setBehaviour(claudeBehaviour)
        await store.refresh()

        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 30)
        #expect(store.displayModel.hiddenTools == [.claude])
    }

    @Test func claudeTimingOutWhileCodexUpdatesKeepsClaudesReading() async throws {
        let claudeRunner = claude(fiveHourUsed: 40)
        let codexRunner = FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": [
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 70, windowDurationMins: 300, resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                    secondary: nil
                ),
                CodexReply.rateLimits(
                    primary: .init(usedPercent: 80, windowDurationMins: 300, resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                    secondary: nil
                ),
            ],
        ])
        let store = makeStore(claude: claudeRunner, codex: codexRunner)
        await store.refresh()

        await claudeRunner.setBehaviour(.timesOut)
        await store.refresh()

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 60)
        #expect(try #require(store.displayModel.potion(.codex, .fiveHour)).level.percent == 20)
    }

    @Test func aSlowClaudeCheckDoesNotHoldUpCodex() async throws {
        let claudeRunner = claude(fiveHourUsed: 40)
        await claudeRunner.holdNextLaunch()
        let store = makeStore(claude: claudeRunner, codex: codex(fiveHourUsed: 70))

        let refreshing = Task { await store.refresh() }
        await waitUntil { store.displayModel.potion(.codex, .fiveHour) != nil }
        #expect(store.displayModel.potion(.claude, .fiveHour) == nil)
        await claudeRunner.releaseHeldLaunch()
        await refreshing.value

        #expect(try #require(store.displayModel.potion(.claude, .fiveHour)).level.percent == 60)
    }
}
