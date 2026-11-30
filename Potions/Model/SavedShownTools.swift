import Foundation

/// Which Tools the user chose to show, from the gear menu's Show items, saved in the
/// app's preferences so the choice is remembered between launches. Every Tool is
/// shown until the user turns it off. Only the choice is saved, never usage.
struct SavedShownTools {
    /// Nil keeps the choice in memory only, as tests that don't care about it do.
    private let defaults: UserDefaults?

    /// Saves into `defaults`, or nowhere when it's nil.
    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults
    }

    /// The Tools to show: all but those saved as hidden.
    func load() -> Set<Tool> {
        Set(Tool.allCases.filter { defaults?.bool(forKey: key($0)) != true })
    }

    /// Saves each Tool as hidden or not, so a Tool added later starts shown.
    func save(_ shown: Set<Tool>) {
        for tool in Tool.allCases {
            defaults?.set(!shown.contains(tool), forKey: key(tool))
        }
    }

    private func key(_ tool: Tool) -> String {
        "hidden.\(tool.cliName)"
    }
}
