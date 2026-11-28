import SwiftUI

/// Shown in place of the Potions while no Tool has a Reading and Demo mode is off.
struct SetupView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("No Readings yet").font(.headline)
            Text("To see your Potions:")
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text("1. Install `claude` or `codex`, and sign in.")
                Text("2. If Potions can't find it, set its path under CLI paths.")
                Text("3. Or turn on Demo mode to try it with made-up Readings.")
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
