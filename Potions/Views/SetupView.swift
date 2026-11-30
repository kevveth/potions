import SwiftUI

/// The first live check and the actions available when neither Tool has a Reading,
/// or, when every Tool is turned off, a way to turn one back on.
struct SetupView: View {
    /// Every Tool is turned off, so there's nothing to check.
    let noToolShown: Bool
    /// Turns a Tool back on, from the "Choose a Tool to show" screen.
    let showTool: (Tool) -> Void
    let checking: Bool
    let problems: [Tool: CheckProblem]
    let chooseCLI: (Tool) -> Void
    let retry: () -> Void
    let tryDemo: () -> Void

    var body: some View {
        if noToolShown {
            VStack(alignment: .leading, spacing: 12) {
                Text("Choose a Tool to show").font(.headline)
                HStack {
                    ForEach(Tool.allCases, id: \.self) { tool in
                        Button("Show \(tool.name)") { showTool(tool) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            checkingOrProblems
        }
    }

    private var checkingOrProblems: some View {
        VStack(alignment: .leading, spacing: 12) {
            if checking {
                HStack {
                    ProgressView().controlSize(.small)
                    Text("Checking for Readings…").font(.headline)
                }
            } else {
                Text("No Readings yet").font(.headline)
                ForEach(Tool.allCases, id: \.self) { tool in
                    if let problem = problems[tool] {
                        problemView(problem, for: tool)
                    }
                }
            }
            HStack {
                if !checking {
                    Button("Retry", action: retry).keyboardShortcut("r")
                }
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
            Text("Couldn’t get a Reading from \(tool.name).")
        }
    }
}
