import AppKit
import Testing

/// The tests run inside Potions.app, so `Bundle.main` is the built app.
struct AppIconTests {
    @Test("The built app carries its own icon")
    func builtAppHasItsIcon() {
        #expect(Bundle.main.object(forInfoDictionaryKey: "CFBundleIconName") as? String == "AppIcon")
        #expect(Bundle.main.image(forResource: "AppIcon") != nil)
    }
}
