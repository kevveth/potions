import Foundation

/// The real ProcessRunner: starts the CLI as a child process and talks to it over
/// pipes. Whatever happens, it leaves no process behind.
struct SystemProcessRunner: ProcessRunner {
    init() {
        // Writing to a CLI that has already exited raises SIGPIPE, which would quit
        // the app. Ignored, the write throws an error instead.
        signal(SIGPIPE, SIG_IGN)
    }

    func run<Result: Sendable>(
        _ launch: CLILaunch,
        timeout: Duration,
        exchange: @escaping @Sendable (any CLISession) async throws -> Result
    ) async throws -> Result {
        let process = Process()
        process.executableURL = launch.executable
        process.arguments = launch.arguments
        process.environment = launch.environment
        process.currentDirectoryURL = launch.workingDirectory
        let stdin = Pipe(), stdout = Pipe()
        process.standardInput = stdin
        process.standardOutput = stdout
        // Never read, so it can't fill up and block the CLI.
        process.standardError = FileHandle.nullDevice
        let (exited, exitedContinuation) = AsyncStream<Void>.makeStream()
        process.terminationHandler = { _ in exitedContinuation.finish() }

        do {
            try process.run()
        } catch {
            throw ProcessRunnerError.couldNotStart
        }
        let session = PipeSession(
            stdin: stdin.fileHandleForWriting, stdout: stdout.fileHandleForReading
        )

        // Stops the CLI: closing stdin asks it to finish, and terminating makes
        // sure. If it ignores that for 3 seconds, it's killed. Its output then
        // closes, which ends any read still waiting.
        var killer: Task<Void, Never>?
        func stop() {
            try? stdin.fileHandleForWriting.close()
            guard killer == nil, process.isRunning else { return }
            process.terminate()
            let pid = process.processIdentifier
            killer = Task {
                guard (try? await Task.sleep(for: .seconds(3))) != nil else { return }
                kill(pid, SIGKILL)
            }
        }
        func waitForExit() async {
            for await _ in exited {}
            killer?.cancel()
        }

        do {
            let result = try await withThrowingTaskGroup(of: Result.self) { group in
                group.addTask { try await exchange(session) }
                group.addTask {
                    try await Task.sleep(for: timeout)
                    throw ProcessRunnerError.timedOut
                }
                // The first to finish wins: the exchange, the timeout, or a
                // cancellation, which makes the sleep throw. The group then waits
                // for the other, which stopping the CLI ends.
                defer {
                    stop()
                    group.cancelAll()
                }
                return try await group.next()!
            }
            await waitForExit()
            return result
        } catch {
            await waitForExit()
            throw error
        }
    }
}

/// Reads and writes JSON lines over the CLI's stdin and stdout pipes.
private actor PipeSession: CLISession {
    private let stdin: FileHandle
    private var lines: AsyncLineSequence<FileHandle.AsyncBytes>.AsyncIterator

    init(stdin: FileHandle, stdout: FileHandle) {
        self.stdin = stdin
        lines = stdout.bytes.lines.makeAsyncIterator()
    }

    func send(_ line: String) async throws {
        try stdin.write(contentsOf: Data((line + "\n").utf8))
    }

    func nextLine() async throws -> String? {
        // Copied out and back, since an actor's stored property can't be changed
        // across an await.
        var lines = self.lines
        defer { self.lines = lines }
        return try await lines.next()
    }
}
