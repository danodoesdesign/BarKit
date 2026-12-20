import BarKit
import BarKitTestSupport
import Foundation
import Testing

private enum AppKey: String, DefaultsKey {
    case autoRotate
    case profile = "brightnessProfile"
}

@Suite("Preferences")
@MainActor
struct PreferencesTests {
    @Test("An unset bool is distinguishable from false")
    func unsetVersusFalse() {
        let preferences = Preferences(defaults: .isolated())
        #expect(!preferences.bool(AppKey.autoRotate))
        #expect(preferences.bool(AppKey.autoRotate, default: true), "unset falls back")

        preferences.set(false, for: AppKey.autoRotate)
        #expect(!preferences.bool(AppKey.autoRotate, default: true), "a stored false wins over the fallback")

        preferences.set(true, for: AppKey.autoRotate)
        #expect(preferences.bool(AppKey.autoRotate))

        preferences.remove(AppKey.autoRotate)
        #expect(preferences.bool(AppKey.autoRotate, default: true))
    }

    @Test("Strings are stored under the key's raw value and nil removes them")
    func strings() {
        let defaults = UserDefaults.isolated()
        let preferences = Preferences(defaults: defaults)
        #expect(preferences.string(AppKey.profile) == nil)

        preferences.set("night", for: AppKey.profile)
        #expect(preferences.string(AppKey.profile) == "night")
        #expect(defaults.string(forKey: "brightnessProfile") == "night")

        preferences.set(nil, for: AppKey.profile)
        #expect(preferences.string(AppKey.profile) == nil)
        #expect(defaults.object(forKey: "brightnessProfile") == nil)
    }

    @Test("Raw keys reach the same storage as typed ones")
    func rawKeys() {
        let preferences = Preferences(defaults: .isolated())
        preferences.set("a", forRawKey: "range.mac.display")
        #expect(preferences.string(forRawKey: "range.mac.display") == "a")

        preferences.set("b", for: AppKey.profile)
        #expect(preferences.string(forRawKey: "brightnessProfile") == "b")

        preferences.set(nil, forRawKey: "range.mac.display")
        #expect(preferences.string(forRawKey: "range.mac.display") == nil)
    }

    @Test("The shared keys keep the spellings the apps shipped with")
    func sharedKeys() {
        #expect(SharedDefaultsKey.menuBarSymbol.rawValue == "menuBarSymbolName")
        #expect(SharedDefaultsKey.showOnlyWhileConnected.rawValue == "showOnlyWhileConnected")
        #expect(SharedDefaultsKey.globalShortcutsEnabled.rawValue == "globalShortcutsEnabled")
    }
}
