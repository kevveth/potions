import SwiftUI

/// Whether the popover follows macOS or is forced light or dark. It can't change
/// the menu bar, which macOS draws.
enum PopoverAppearance: String, CaseIterable {
    case system, light, dark

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// Nil follows macOS.
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

extension View {
    /// Applies the user's choice of appearance while this view exists. The app's only
    /// windows are the popover and the floating window, so setting the app's appearance
    /// changes just those. Both apply it, because either can be the first to open.
    func applyingChosenAppearance() -> some View {
        modifier(ChosenAppearance())
    }
}

private struct ChosenAppearance: ViewModifier {
    @AppStorage("popoverAppearance") private var appearance = PopoverAppearance.system

    func body(content: Content) -> some View {
        content.onChange(of: appearance, initial: true) {
            NSApplication.shared.appearance = appearance.nsAppearance
        }
    }
}
