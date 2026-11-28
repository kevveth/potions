import SwiftUI

struct LaunchAtLoginView: View {
    let model: LaunchAtLogin

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Toggle("Launch at login", isOn: Binding(get: { model.isOn }, set: model.set))
                .toggleStyle(.switch)
                .controlSize(.small)
            if model.needsApproval {
                Text("Approve Potions in System Settings > General > Login Items.")
                    .font(.caption).foregroundStyle(.orange)
            }
            if let errorText = model.errorText {
                Text(errorText).font(.caption).foregroundStyle(.red)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
