import Foundation
import Testing
@testable import Potions

/// Finding the Tools' CLIs as an app launched from Finder must: a path set in
/// settings, then the usual locations, then the login shell. Seen through what the
/// ReadingStore asks the fake ProcessRunner to launch. The CLIs are empty files in a
/// temporary folder, and a fake login shell prints scripted lines.
@MainActor
struct FindingCLIsTests {
    let clock = TestClock()
    let disk = TemporaryFolder()
    let paths = InMemoryCLIPaths()
    /// Stands in for `/opt/homebrew/bin` and the other usual locations.
    var usualFolder: URL { disk.folder("usual") }

    func makeStore(
        _ runner: FakeProcessRunner,
        shell: FakeLoginShell = FakeLoginShell(prints: [])
    ) -> ReadingStore {
        let locator = CLILocator(
            overrides: paths,
            folders: [usualFolder],
            loginShell: LoginShell(shell: URL(filePath: "/fake/bin/zsh"), runner: shell)
        )
        return ReadingStore(isDemoMode: false, clock: { clock.now }, liveSources: [
            CodexReadingSource(locator: locator, runner: runner, pause: { _ in }),
        ], cliPaths: paths)
    }

    /// Codex answering at once, with 40% of its 5h Window used.
    func codex(fiveHourUsed: [Double] = [40]) -> FakeProcessRunner {
        FakeProcessRunner(replies: [
            "initialize": [CodexReply.initialized],
            "account/rateLimits/read": fiveHourUsed.map { used in
                CodexReply.rateLimits(
                    primary: .init(usedPercent: used, windowDurationMins: 300, resetsAt: Int(clock.now.timeIntervalSince1970) + 3600),
                    secondary: nil
                )
            },
        ])
    }

    // MARK: - Precedence

    @Test func aPathSetInSettingsComesFirst() async throws {
        disk.executable("usual/codex")
        let chosen = disk.executable("chosen/codex")
        paths.setPath(chosen.path, for: "codex")
        let runner = codex()
        let store = makeStore(runner)

        await store.refresh()

        #expect(await runner.launches.map(\.executable.path) == [chosen.path])
    }

    @Test func theUsualLocationsComeBeforeTheLoginShell() async throws {
        let usual = disk.executable("usual/codex")
        let elsewhere = disk.executable("elsewhere/codex")
        let shell = FakeLoginShell(prints: [elsewhere.path])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.map(\.executable.path) == [usual.path])
        #expect(await shell.launches.isEmpty)
    }

    @Test func theLoginShellIsAskedLast() async throws {
        let elsewhere = disk.executable("elsewhere/codex")
        let shell = FakeLoginShell(prints: [elsewhere.path])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.map(\.executable.path) == [elsewhere.path])
        let asked = try #require(await shell.launches.first)
        #expect(asked.launch.executable.path == "/fake/bin/zsh")
        #expect(asked.launch.arguments.first == "-lc")
        #expect(asked.launch.arguments.last?.contains("command -v codex") == true)
    }

    // MARK: - What the login shell prints

    @Test func startupTextBeforeTheShellsAnswerIsSkipped() async throws {
        let elsewhere = disk.executable("elsewhere/codex")
        let shell = FakeLoginShell(prints: [
            "Welcome back! Today's tip: /tmp is cleared on restart.",
            "/usr/local/bin/something-else",
            "potions-path:/usr/bin",
            elsewhere.path,
        ])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.map(\.executable.path) == [elsewhere.path])
    }

    @Test(arguments: [
        "codex not found",
        "codex: aliased to npx codex",
        "potions-path:/usr/bin",
    ])
    func aLastLineThatIsNotAnAbsolutePathIsIgnored(last: String) async {
        disk.executable("elsewhere/codex")
        let shell = FakeLoginShell(prints: [disk.folder("elsewhere").appending(path: "codex").path, last])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.isEmpty)
        #expect(store.displayModel.hiddenTools.contains(.codex))
    }

    @Test func aLoginShellThatHangsIsGivenUpOnAfter5Seconds() async throws {
        let shell = FakeLoginShell(hangs: true)
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await shell.launches.map(\.timeout) == [.seconds(5)])
        #expect(await runner.launches.isEmpty)
        #expect(store.displayModel.hiddenTools.contains(.codex))
    }

    // MARK: - Only executable files

    @Test func aNonExecutableFileIsNotACLI() async throws {
        let notRunnable = disk.file("chosen/codex")
        paths.setPath(notRunnable.path, for: "codex")
        disk.file("usual/codex")
        let shell = FakeLoginShell(prints: [notRunnable.path])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.isEmpty)
        #expect(store.displayModel.hiddenTools.contains(.codex))
    }

    @Test func aFolderIsNotACLI() async throws {
        let folder = disk.folder("chosen/codex")
        paths.setPath(folder.path, for: "codex")
        let shell = FakeLoginShell(prints: [folder.path])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        #expect(await runner.launches.isEmpty)
    }

    @Test func aPathSetInSettingsThatStopsWorkingFallsBackToTheUsualLocations() async throws {
        let usual = disk.executable("usual/codex")
        paths.setPath(disk.root.appending(path: "deleted/codex").path, for: "codex")
        let runner = codex()
        let store = makeStore(runner)

        await store.refresh()

        #expect(await runner.launches.map(\.executable.path) == [usual.path])
    }

    // MARK: - The PATH a CLI runs with

    @Test func aCLIRunsWithItsOwnFolderAndTheUsualLocations() async throws {
        let chosen = disk.executable("chosen/codex")
        paths.setPath(chosen.path, for: "codex")
        let runner = codex()
        let store = makeStore(runner)

        await store.refresh()

        let launch = try #require(await runner.launches.first)
        #expect(launch.environment["PATH"] == [
            disk.folder("chosen").path, usualFolder.path, "/usr/bin", "/bin",
        ].joined(separator: ":"))
    }

    /// So that a `#!/usr/bin/env node` script can find `node` wherever the user's
    /// shell finds it.
    @Test func aCLIFoundByTheLoginShellAlsoGetsTheShellsPATH() async throws {
        let elsewhere = disk.executable("elsewhere/codex")
        let shell = FakeLoginShell(prints: [
            "potions-path:/opt/node/bin:/usr/bin",
            elsewhere.path,
        ])
        let runner = codex()
        let store = makeStore(runner, shell: shell)

        await store.refresh()

        let launch = try #require(await runner.launches.first)
        #expect(launch.environment["PATH"] == [
            disk.folder("elsewhere").path, usualFolder.path, "/usr/bin", "/bin", "/opt/node/bin",
        ].joined(separator: ":"))
    }
}
