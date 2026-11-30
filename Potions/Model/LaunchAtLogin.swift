import Foundation
import Observation
import ServiceManagement

enum LoginItemStatus: Equatable {
    case notRegistered, enabled, requiresApproval, notFound
}

/// The thin seam over `SMAppService.mainApp`, so the model can be tested with a fake.
protocol LoginItem {
    /// What the system says about the login item now.
    var status: LoginItemStatus { get }
    /// Asks the system to open the app at login.
    func register() throws
    /// Asks the system to stop opening the app at login.
    func unregister() throws
}

struct MainAppLoginItem: LoginItem {
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        case .notFound: .notFound
        default: .notRegistered
        }
    }
    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
}

/// The launch-at-login toggle. It keeps no copy of the setting: `refresh()` reads
/// the system's status, and the popover calls it every time it opens, so the toggle
/// always matches System Settings.
@MainActor
@Observable
final class LaunchAtLogin {
    /// The system's status as of the last `refresh()` or change.
    private(set) var status: LoginItemStatus
    /// From the last failed register or unregister, cleared by the next `refresh()`.
    private(set) var errorText: String?
    private let item: any LoginItem

    /// Reads the status straight away. Tests pass a fake item.
    init(item: any LoginItem = MainAppLoginItem()) {
        self.item = item
        status = item.status
    }

    /// On, or waiting for the user to approve it in System Settings.
    var isOn: Bool { status == .enabled || status == .requiresApproval }
    /// Registered, but the user still has to approve it in System Settings.
    var needsApproval: Bool { status == .requiresApproval }

    /// Reads the system's status again and clears the last error.
    func refresh() {
        errorText = nil
        status = item.status
    }

    /// Registers or unregisters the app, keeping the error text if that fails, then
    /// reads the status back.
    func set(_ on: Bool) {
        do {
            if on { try item.register() } else { try item.unregister() }
            errorText = nil
        } catch {
            errorText = error.localizedDescription
        }
        status = item.status
    }
}
