import SwiftUI

/// The first live check and the actions available when neither Tool has a Reading,
/// or, when every Tool is turned off, a way to turn one back on.
struct SetupView: View {
    /// The mutually exclusive setup outcome selected by the ReadingStore.
    let state: ReadingStore.SetupState
    /// Turns a Tool back on, from the "Choose what to show" screen.
    let showTool: (Tool) -> Void
    let chooseCLI: (Tool) -> Void
    let retry: () -> Void
    let tryDemo: () -> Void

    var body: some View {
        switch state {
        case .chooseTool:
            VStack(alignment: .leading, spacing: 12) {
                Text("Choose what to show").font(.headline)
                HStack {
                    ForEach(Tool.allCases, id: \.self) { tool in
                        Button("Show \(tool.name)") { showTool(tool) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .checking:
            checkingView
        case .problems(let problems):
            problemsView(problems)
        }
    }

    private var checkingView: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                ProgressView().controlSize(.small)
                Text("Checking your limits…").font(.headline)
            }
            HStack {
                Button("Try Demo mode", action: tryDemo)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func problemsView(_ problems: [Tool: CheckProblem]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Can’t see your limits yet").font(.headline)
            ForEach(Tool.allCases, id: \.self) { tool in
                if let problem = problems[tool] { problemView(problem, for: tool) }
            }
            HStack {
                Button("Retry", action: retry).keyboardShortcut("r")
                Button("Try Demo mode", action: tryDemo)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func problemView(_ problem: CheckProblem, for tool: Tool) -> some View {
        switch problem {
        case .cliMissing, .cannotLaunch:
            VStack(alignment: .leading, spacing: 4) {
                Text(problem == .cliMissing
                     ? "Install the \(tool.name) CLI or choose an existing copy."
                     : "Potions couldn’t open the \(tool.name) CLI.")
                Button("Choose \(tool.name) CLI…") { chooseCLI(tool) }
            }
        case .signedOut:
            Text("Sign in with the \(tool.name) CLI, then retry.")
        case .limitsUnavailable:
            Text("\(tool.name) didn’t report usage limits for this account.")
        case .failed:
            Text("Couldn’t get your limits from \(tool.name).")
        }
    }
}
