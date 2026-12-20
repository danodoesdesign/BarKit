import BarKit
import BarKitTestSupport
import Foundation
import Testing

/// An app whose stored setting predates the shared key's spelling.
private enum LegacyKey: String, DefaultsKey {
    case showOnlyWhenConnected
}

/// Records whether the removal handler ran, since the default one quits.
@MainActor
private final class RemovalProbe {
    var removed = 0
}

@Suite("Menu bar presence")
@MainActor
struct MenuBarPresenceTests {
    private func makePresence(
        defaults: UserDefaults = .isolated(),
        key: any DefaultsKey = SharedDefaultsKey.showOnlyWhileConnected
    ) -> MenuBarPresence {
        MenuBarPresence(preferences: Preferences(defaults: defaults), key: key, identity: .test)
    }

    @Test("The item is visible by default, connected or not")
    func visibleByDefault() {
        let presence = makePresence()
        #expect(!presence.showsOnlyWhileConnected)
        #expect(presence.isVisible)
        presence.isConnected = true
        #expect(presence.isVisible)
        presence.isConnected = false
        #expect(presence.isVisible)
        #expect(presence.isInserted.wrappedValue)
    }

    @Test("Show-only hides the item while disconnected and shows it while connected")
    func showOnlyFollowsConnection() {
        let presence = makePresence()
        presence.isConnected = true
        presence.setShowsOnlyWhileConnected(true)
        #expect(presence.isVisible)

        presence.isConnected = false
        #expect(!presence.isVisible, "hidden once the device has gone")
        #expect(!presence.isInserted.wrappedValue)

        presence.isConnected = true
        #expect(presence.isVisible)
    }

    @Test("Turning the setting on while disconnected keeps the item until the device next disconnects")
    func turningOnWhileDisconnectedDoesNotVanish() {
        let presence = makePresence()
        presence.isConnected = false
        presence.setShowsOnlyWhileConnected(true)
        #expect(presence.isVisible)
        #expect(presence.isRevealedWhileDisconnected)

        presence.setShowsOnlyWhileConnected(false)
        #expect(presence.isVisible)
        #expect(!presence.isRevealedWhileDisconnected)
    }

    @Test("A reveal while disconnected shows the item until the next connection")
    func revealWhileDisconnected() {
        let presence = makePresence()
        presence.isConnected = true
        presence.setShowsOnlyWhileConnected(true)
        presence.isConnected = false
        #expect(!presence.isVisible)

        presence.reveal()
        #expect(presence.isVisible)
        #expect(presence.isRevealedWhileDisconnected)

        presence.isConnected = true
        #expect(presence.isVisible)
        #expect(!presence.isRevealedWhileDisconnected, "a connection spends the reveal")

        presence.isConnected = false
        #expect(!presence.isVisible, "hidden again once the device has gone")
    }

    @Test("A reveal is a no-op while connected or while the setting is off")
    func revealIsANoOpOtherwise() {
        let presence = makePresence()
        presence.isConnected = true
        presence.setShowsOnlyWhileConnected(true)
        presence.reveal()
        #expect(!presence.isRevealedWhileDisconnected)

        presence.setShowsOnlyWhileConnected(false)
        presence.isConnected = false
        presence.reveal()
        #expect(!presence.isRevealedWhileDisconnected)
        #expect(presence.isVisible)
    }

    @Test("Removing the item calls the handler; the binding forwards only a removal while shown")
    func itemWasRemovedCallsHandler() {
        let presence = makePresence()
        let probe = RemovalProbe()
        presence.onRemoved = { probe.removed += 1 }

        presence.itemWasRemoved()
        #expect(probe.removed == 1)

        // macOS setting the binding to false while the item is shown is a ⌘-drag out.
        presence.isInserted.wrappedValue = false
        #expect(probe.removed == 2)

        // A hide driven by the setting is not a removal.
        presence.isConnected = false
        presence.setShowsOnlyWhileConnected(true)
        presence.isConnected = true
        presence.isConnected = false
        #expect(!presence.isVisible)
        presence.isInserted.wrappedValue = false
        #expect(probe.removed == 2)

        // Setting it true is never a removal either.
        presence.isInserted.wrappedValue = true
        #expect(probe.removed == 2)
    }

    @Test("The setting round-trips through the shared key")
    func settingPersistsThroughSharedKey() {
        let defaults = UserDefaults.isolated()
        let presence = makePresence(defaults: defaults)
        presence.setShowsOnlyWhileConnected(true)
        #expect(defaults.bool(forKey: "showOnlyWhileConnected"))

        let reopened = makePresence(defaults: defaults)
        #expect(reopened.showsOnlyWhileConnected)

        reopened.setShowsOnlyWhileConnected(false)
        #expect(defaults.object(forKey: "showOnlyWhileConnected") as? Bool == false)
        #expect(!makePresence(defaults: defaults).showsOnlyWhileConnected)
    }

    @Test("An app's own key spelling keeps its stored setting")
    func settingPersistsThroughCustomKey() {
        let defaults = UserDefaults.isolated()
        defaults.set(true, forKey: "showOnlyWhenConnected")

        let presence = makePresence(defaults: defaults, key: LegacyKey.showOnlyWhenConnected)
        #expect(presence.showsOnlyWhileConnected, "the installed setting is read from the app's key")
        #expect(!makePresence(defaults: defaults).showsOnlyWhileConnected, "the shared key is untouched")

        presence.setShowsOnlyWhileConnected(false)
        #expect(defaults.object(forKey: "showOnlyWhenConnected") as? Bool == false)
        #expect(defaults.object(forKey: "showOnlyWhileConnected") == nil)
    }
}
