import SwiftUI

/// Lets the user set or clear the path to each Tool's CLI, for one Potions can't
/// find on its own. A path that isn't an executable file is reported, not saved.
struct CLIPathsView: View {
    let store: ReadingStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Tool.allCases, id: \.self) { tool in
                CLIPathRow(store: store, tool: tool)
            }
        }
    }
}

private struct CLIPathRow: View {
    let store: ReadingStore
    let tool: Tool
    @State private var text = ""
    @State private var isInvalid = false

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(tool.cliName)
                    .frame(width: 50, alignment: .leading)
                TextField(tool.cliName, text: $text, prompt: Text("Found automatically"))
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(save)
                Button("Clear") {
                    text = ""
                    save()
                }
                .disabled(store.cliPath(for: tool) == nil && text.isEmpty)
            }
            if isInvalid {
                Text("Not an executable file, so not saved.")
                    .font(.caption)
                    .foregroundStyle(.red)
            }
        }
        .controlSize(.small)
        .onAppear { text = store.cliPath(for: tool) ?? "" }
    }

    /// Saves the typed path, or clears it if the field is empty.
    private func save() {
        let path = (text.trimmingCharacters(in: .whitespaces) as NSString).expandingTildeInPath
        isInvalid = !store.setCLIPath(path.isEmpty ? nil : path, for: tool)
    }
}
