import Foundation
import Testing
@testable import Potions

/// Launch at login, seen through its model with a fake login item. The real one
/// (SMAppService) can't be unit-tested.
@MainActor
struct LaunchAtLoginTests {
    final class FakeLoginItem: LoginItem {
        var status: LoginItemStatus
        var registerError: Error?
        init(_ status: LoginItemStatus) { self.status = status }

        func register() throws {
            if let registerError { throw registerError }
            status = .enabled
        }
        func unregister() throws { status = .notRegistered }
    }

    struct Refused: Error, LocalizedError {
        var errorDescription: String? { "Refused." }
    }

    @Test func isOffUntilTheUserTurnsItOn() {
        let model = LaunchAtLogin(item: FakeLoginItem(.notRegistered))

        #expect(!model.isOn)
        #expect(!model.needsApproval)
    }

    @Test func turningItOnAndOffRegistersAndUnregisters() {
        let item = FakeLoginItem(.notRegistered)
        let model = LaunchAtLogin(item: item)

        model.set(true)
        #expect(model.isOn)
        #expect(item.status == .enabled)

        model.set(false)
        #expect(!model.isOn)
        #expect(item.status == .notRegistered)
    }

    @Test func itFollowsSystemSettingsEachTimeItRefreshes() {
        let item = FakeLoginItem(.enabled)
        let model = LaunchAtLogin(item: item)
        #expect(model.isOn)

        item.status = .notRegistered
        model.refresh()

        #expect(!model.isOn)
    }

    @Test func saysWhenSystemSettingsNeedsToApproveIt() {
        let model = LaunchAtLogin(item: FakeLoginItem(.requiresApproval))

        #expect(model.needsApproval)
        #expect(model.isOn)
    }

    @Test func showsARegistrationErrorUntilTheNextRefresh() {
        let item = FakeLoginItem(.notRegistered)
        item.registerError = Refused()
        let model = LaunchAtLogin(item: item)

        model.set(true)

        #expect(model.errorText == "Refused.")
        #expect(!model.isOn)

        model.refresh()
        #expect(model.errorText == nil)
    }
}
