import AppKit
import BarKit
import BarKitHotkeys
import BarKitTestSupport
import Foundation
import Testing

/// The hotkeys a test app offers; the enum is both the hotkey id and the
/// preference key its shortcut is stored under.
private enum TestHotkey: String, DefaultsKey {
    case up = "brightnessUpShortcut"
    case down = "brightnessDownShortcut"
}

/// An app whose on/off setting predates the shared key's spelling.
private enum LegacyKey: String, DefaultsKey {
    case hotkeysOn
}

/// Counts what the hotkeys did.
@MainActor
private final class ActionProbe {
    var ups = 0
    var downs = 0
    var intercepted: [MediaKey] = []
}

@Suite("Hotkey coordinator")
@MainActor
struct HotkeyCoordinatorTests {
    private let commandOption: NSEvent.ModifierFlags = [.command, .option]
    private var defaultUp: KeyboardShortcutSpec {
        KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: commandOption)
    }
    private var defaultDown: KeyboardShortcutSpec {
        KeyboardShortcutSpec(key: .mediaKey(.brightnessDown), modifiers: commandOption)
    }

    private func makeCoordinator(
        defaults: UserDefaults = .isolated(),
        monitor: FakeHotkeyMonitor = FakeHotkeyMonitor(),
        probe: ActionProbe = ActionProbe(),
        enabledKey: any DefaultsKey = SharedDefaultsKey.globalShortcutsEnabled
    ) -> HotkeyCoordinator<TestHotkey> {
        HotkeyCoordinator(
            hotkeys: [
                Hotkey(id: .up, title: "Brighter", preferenceKey: TestHotkey.up, defaultShortcut: defaultUp) {
                    probe.ups += 1
                },
                Hotkey(id: .down, title: "Dimmer", preferenceKey: TestHotkey.down, defaultShortcut: defaultDown) {
                    probe.downs += 1
                },
            ],
            preferences: Preferences(defaults: defaults),
            enabledKey: enabledKey,
            clock: ImmediateClock(),
            monitor: monitor,
            identity: .test
        )
    }

    @Test("Nothing stored means the default shortcut, and nothing runs until enabled")
    func defaultsWhenNothingStored() {
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(monitor: monitor)
        #expect(!coordinator.isEnabled)
        #expect(coordinator.shortcut(for: .up) == defaultUp)
        #expect(coordinator.shortcut(for: .down) == defaultDown)
        #expect(coordinator.problem == nil)
        #expect(monitor.startCount == 0, "the monitor is not touched until something wants it")
        #expect(coordinator.hotkeys.map(\.title) == ["Brighter", "Dimmer"])
    }

    @Test("A shortcut round-trips through the hotkey's preference key")
    func shortcutPersistsThroughPreferenceKey() {
        let defaults = UserDefaults.isolated()
        let coordinator = makeCoordinator(defaults: defaults)
        let f1 = KeyboardShortcutSpec(keyCode: 122, modifiers: [.control])
        coordinator.setShortcut(f1, for: .up)
        #expect(coordinator.shortcut(for: .up) == f1)
        #expect(coordinator.shortcut(for: .down) == defaultDown, "the other hotkey is untouched")
        #expect(defaults.string(forKey: "brightnessUpShortcut") == f1.encoded)
        #expect(defaults.object(forKey: "brightnessDownShortcut") == nil)

        let reopened = makeCoordinator(defaults: defaults)
        #expect(reopened.shortcut(for: .up) == f1)
        #expect(reopened.shortcut(for: .down) == defaultDown)
    }

    @Test("The strings an app already stores keep decoding")
    func legacyStoredStringDecodes() {
        let defaults = UserDefaults.isolated()
        // ⌥⌘ is option (1 << 19) | command (1 << 20); "bd" is Brightness Down.
        defaults.set("1572864:bd", forKey: "brightnessUpShortcut")
        defaults.set("garbage", forKey: "brightnessDownShortcut")
        let coordinator = makeCoordinator(defaults: defaults)
        #expect(coordinator.shortcut(for: .up) == defaultDown, "the stored string wins over the default")
        #expect(coordinator.shortcut(for: .down) == defaultDown, "an undecodable string falls back to the default")
    }

    @Test("Enabling starts the monitor with one binding per hotkey, and a press runs the action")
    func enablingBindsEveryHotkey() {
        let defaults = UserDefaults.isolated()
        let monitor = FakeHotkeyMonitor()
        let probe = ActionProbe()
        let coordinator = makeCoordinator(defaults: defaults, monitor: monitor, probe: probe)

        coordinator.setEnabled(true)
        #expect(coordinator.isEnabled)
        #expect(defaults.bool(forKey: "globalShortcutsEnabled"))
        #expect(monitor.isRunning)
        #expect(monitor.accessRequests == 0, "no prompt while already trusted")
        #expect(monitor.boundShortcuts == [defaultUp, defaultDown])
        #expect(coordinator.problem == nil)

        #expect(monitor.press(mediaKey: .brightnessUp) == false, "a plain press is not the ⌥⌘ shortcut")
        coordinator.setShortcut(KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: []), for: .up)
        #expect(monitor.press(mediaKey: .brightnessUp))
        #expect(probe.ups == 1, "one press, down and up, runs the action once")

        coordinator.setShortcut(KeyboardShortcutSpec(keyCode: 125, modifiers: [.control]), for: .down)
        #expect(monitor.press(keyCode: 125, modifiers: [.control]))
        #expect(!monitor.press(keyCode: 125, modifiers: [.shift]))
        #expect(probe.downs == 1)
        #expect(probe.ups == 1)
    }

    @Test("Disabling stops the monitor and persists the setting")
    func disablingStops() {
        let defaults = UserDefaults.isolated()
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(defaults: defaults, monitor: monitor)
        coordinator.setEnabled(true)
        #expect(monitor.isRunning)

        coordinator.setEnabled(false)
        #expect(!coordinator.isEnabled)
        #expect(!monitor.isRunning)
        #expect(monitor.bindings.isEmpty)
        #expect(defaults.object(forKey: "globalShortcutsEnabled") as? Bool == false)
        #expect(!makeCoordinator(defaults: defaults).isEnabled)
    }

    @Test("An app's own key spelling keeps its stored setting")
    func enabledPersistsThroughCustomKey() {
        let defaults = UserDefaults.isolated()
        defaults.set(true, forKey: "hotkeysOn")
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(defaults: defaults, monitor: monitor, enabledKey: LegacyKey.hotkeysOn)
        #expect(coordinator.isEnabled, "read from the app's key")
        #expect(monitor.startCount == 0, "loading the setting does not start the monitor; the app calls update()")

        coordinator.update()
        #expect(monitor.isRunning)

        coordinator.setEnabled(false)
        #expect(defaults.object(forKey: "hotkeysOn") as? Bool == false)
        #expect(defaults.object(forKey: "globalShortcutsEnabled") == nil)
    }

    @Test("Configuring before the first update starts nothing; afterwards every change is applied")
    func configurationBeforeFirstUpdateStartsNothing() {
        let defaults = UserDefaults.isolated()
        defaults.set(true, forKey: "globalShortcutsEnabled")
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(defaults: defaults, monitor: monitor)
        #expect(coordinator.isEnabled)

        coordinator.isActive = false
        coordinator.isActive = true
        coordinator.mediaKeyInterceptor = { _ in true }
        #expect(monitor.startCount == 0, "the initialiser's promise: nothing runs until update()")
        #expect(monitor.stopCount == 0)
        #expect(!monitor.isRunning)

        coordinator.update()
        #expect(monitor.isRunning)
        #expect(monitor.mediaKeyInterceptor != nil)
        #expect(monitor.boundShortcuts == [defaultUp, defaultDown])

        coordinator.isActive = false
        #expect(monitor.bindings.isEmpty, "after the first update, isActive is applied at once")
        #expect(monitor.isRunning, "the interceptor still wants the monitor")
        coordinator.mediaKeyInterceptor = nil
        #expect(!monitor.isRunning, "and so is the interceptor")
    }

    @Test("setEnabled(true) counts as the first start, so later configuration applies")
    func setEnabledStartsTheCoordinator() {
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(monitor: monitor)
        coordinator.setEnabled(true)
        #expect(monitor.isRunning)
        coordinator.isActive = false
        #expect(!monitor.isRunning)
    }

    @Test("Going inactive stops the monitor without changing the persisted setting")
    func inactiveStopsWithoutPersisting() {
        let defaults = UserDefaults.isolated()
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(defaults: defaults, monitor: monitor)
        coordinator.setEnabled(true)
        #expect(monitor.isRunning)

        coordinator.isActive = false
        #expect(!monitor.isRunning)
        #expect(coordinator.isEnabled, "the user's setting is untouched")
        #expect(defaults.bool(forKey: "globalShortcutsEnabled"))
        #expect(coordinator.problem == nil)

        coordinator.isActive = true
        #expect(monitor.isRunning)
        #expect(monitor.boundShortcuts == [defaultUp, defaultDown])
    }

    @Test("An interceptor keeps the monitor running while the hotkeys are off")
    func interceptorRunsWithoutHotkeys() {
        let monitor = FakeHotkeyMonitor()
        let probe = ActionProbe()
        let coordinator = makeCoordinator(monitor: monitor, probe: probe)
        #expect(!coordinator.isEnabled)

        coordinator.mediaKeyInterceptor = { key in
            probe.intercepted.append(key)
            return key == .brightnessDown
        }
        coordinator.update()
        #expect(monitor.isRunning)
        #expect(monitor.bindings.isEmpty, "no hotkey bindings while the setting is off")
        #expect(monitor.press(mediaKey: .brightnessDown), "swallowed by the interceptor")
        #expect(!monitor.press(mediaKey: .brightnessUp), "let through by the interceptor and nothing bound")
        #expect(probe.intercepted == [.brightnessDown, .brightnessUp])

        // Hotkeys on: the interceptor still sees plain presses first.
        coordinator.setEnabled(true)
        coordinator.setShortcut(KeyboardShortcutSpec(key: .mediaKey(.brightnessDown), modifiers: []), for: .down)
        #expect(monitor.press(mediaKey: .brightnessDown))
        #expect(probe.downs == 0, "the interceptor swallowed it before the binding")

        coordinator.mediaKeyInterceptor = nil
        #expect(monitor.isRunning, "the hotkeys still want it")
        #expect(monitor.press(mediaKey: .brightnessDown))
        #expect(probe.downs == 1)

        coordinator.setEnabled(false)
        #expect(!monitor.isRunning, "nothing wants it now")
    }

    @Test("Missing access sets the problem, prompts, and starts the hotkeys once access is granted")
    func recheckRestartsOnceTrusted() async {
        let monitor = FakeHotkeyMonitor(isTrusted: false)
        let coordinator = makeCoordinator(monitor: monitor)
        #expect(!coordinator.isTrusted)

        coordinator.setEnabled(true)
        #expect(monitor.accessRequests == 1, "turning on shows the system prompt")
        #expect(!monitor.isRunning)
        let problem = coordinator.problem ?? ""
        #expect(problem.hasPrefix("Test App needs Accessibility access"))
        #expect(problem.contains("Turn Test App on under Privacy & Security › Accessibility"))
        #expect(coordinator.accessRecheckTask != nil)

        // The user grants access in System Settings; the next check finds it.
        monitor.isTrusted = true
        await coordinator.accessRecheckTask?.value
        #expect(coordinator.problem == nil)
        #expect(monitor.isRunning)
        #expect(monitor.boundShortcuts == [defaultUp, defaultDown])
        #expect(coordinator.accessRecheckTask == nil, "the recheck ends once the hotkeys run")
    }

    @Test("The recheck gives up after its attempts and keeps the problem")
    func recheckGivesUp() async {
        let monitor = FakeHotkeyMonitor(isTrusted: false)
        let coordinator = makeCoordinator(monitor: monitor)
        coordinator.setEnabled(true)
        let task = coordinator.accessRecheckTask
        await task?.value
        #expect(coordinator.problem != nil)
        #expect(!monitor.isRunning)
        #expect(monitor.startCount == 1, "the loop only restarts once trusted")
    }

    @Test("A tap that fails while already trusted reports its reason without a recheck loop")
    func failedTapWhileTrustedDoesNotRecheck() {
        let monitor = FakeHotkeyMonitor(isTrusted: true)
        monitor.startResult = .failed("x")
        let coordinator = makeCoordinator(monitor: monitor)
        coordinator.setEnabled(true)
        #expect(coordinator.problem == "x")
        #expect(!monitor.isRunning)
        #expect(coordinator.accessRecheckTask == nil, "nothing to wait for: access is already granted")
        #expect(monitor.startCount == 1, "no retry on a clock; it would fail the same way")

        coordinator.setEnabled(false)
        #expect(coordinator.problem == nil)
    }

    @Test("The recheck loop does not re-run update while access is still missing")
    func recheckOnlyActsOnAFlip() async {
        let monitor = FakeHotkeyMonitor(isTrusted: false)
        let coordinator = makeCoordinator(monitor: monitor)
        coordinator.setEnabled(true)
        #expect(coordinator.accessRecheckTask != nil)
        await coordinator.accessRecheckTask?.value
        #expect(monitor.startCount == 1, "150 checks with nothing changed call start once, at setEnabled")
        #expect(coordinator.problem != nil)
    }

    @Test("Recording suspends the monitor so the keys being recorded pass through")
    func recordingSuspends() {
        let monitor = FakeHotkeyMonitor()
        let probe = ActionProbe()
        let coordinator = makeCoordinator(monitor: monitor, probe: probe)
        coordinator.setEnabled(true)
        coordinator.setShortcut(KeyboardShortcutSpec(keyCode: 122, modifiers: []), for: .up)

        coordinator.setRecording(true)
        #expect(monitor.isSuspended)
        #expect(!monitor.press(keyCode: 122))
        #expect(probe.ups == 0)

        coordinator.setRecording(false)
        #expect(!monitor.isSuspended)
        #expect(monitor.press(keyCode: 122))
        #expect(probe.ups == 1)
    }

    @Test("Stop tears everything down, and update brings it back")
    func stopAndUpdate() {
        let monitor = FakeHotkeyMonitor()
        let coordinator = makeCoordinator(monitor: monitor)
        coordinator.mediaKeyInterceptor = { _ in true }
        coordinator.setEnabled(true)
        #expect(monitor.isRunning)

        coordinator.stop()
        #expect(!monitor.isRunning)
        #expect(monitor.mediaKeyInterceptor == nil)
        #expect(coordinator.isEnabled, "stop is not a setting change")

        coordinator.update()
        #expect(monitor.isRunning)
        #expect(monitor.mediaKeyInterceptor != nil)
        #expect(monitor.boundShortcuts == [defaultUp, defaultDown])
    }
}
