import BarKit
import Observation

/// An app's global hotkeys on top of a `HotkeyMonitoring`: the on/off
/// setting and each hotkey's shortcut persisted through the app's keys, the
/// Accessibility access dance, and a media key interceptor that can keep the
/// monitor running while the hotkeys themselves are off.
@Observable
@MainActor
public final class HotkeyCoordinator<ID: Hashable & Sendable> {
    public let hotkeys: [Hotkey<ID>]
    /// The user's setting, loaded from `enabledKey`.
    public private(set) var isEnabled: Bool
    /// The app's own switch: off while another mode owns the keys. Not
    /// persisted; the user's setting is untouched. Changing it before the
    /// first `update()` only configures; nothing starts until then.
    public var isActive = true {
        didSet {
            if hasStarted, isActive != oldValue {
                update()
            }
        }
    }
    /// Sees every unmodified media key-down before the bindings do, whether
    /// or not the hotkeys are on. Return `true` to swallow the press; the
    /// key-up is swallowed with it. Setting it keeps the monitor running
    /// while the hotkeys are off. Like `isActive`, setting it before the
    /// first `update()` only configures.
    @ObservationIgnored public var mediaKeyInterceptor: (@MainActor (MediaKey) -> Bool)? {
        didSet {
            if hasStarted {
                update()
            }
        }
    }
    /// Why the hotkeys are not running when something wants them.
    public private(set) var problem: String?
    /// The pending Accessibility recheck, exposed so tests can await it.
    @ObservationIgnored public private(set) var accessRecheckTask: Task<Void, Never>?

    /// Set by the first explicit `update()` (which `setEnabled` and
    /// `setShortcut` call). Until then the initialiser's promise holds: the
    /// coordinator loads state and configures but touches no monitor.
    @ObservationIgnored private var hasStarted = false
    private var shortcuts: [ID: KeyboardShortcutSpec] = [:]
    private let preferences: Preferences
    private let enabledKey: any DefaultsKey
    private let clock: any Clock<Duration>
    private let monitor: any HotkeyMonitoring
    private let identity: AppIdentity

    /// How long the coordinator keeps looking for the grant after the user
    /// is sent to System Settings: 150 checks two seconds apart.
    public static var accessRecheckAttempts: Int { 150 }
    public static var accessRecheckInterval: Duration { .seconds(2) }

    /// - Parameters:
    ///   - hotkeys: One per shortcut the app offers, in the order Settings
    ///     lists them.
    ///   - enabledKey: Where the on/off setting is stored.
    ///   - monitor: The system collaborator; `nil` installs a real event tap.
    public init(
        hotkeys: [Hotkey<ID>],
        preferences: Preferences,
        enabledKey: any DefaultsKey = SharedDefaultsKey.globalShortcutsEnabled,
        clock: any Clock<Duration> = ContinuousClock(),
        monitor: (any HotkeyMonitoring)? = nil,
        identity: AppIdentity
    ) {
        self.hotkeys = hotkeys
        self.preferences = preferences
        self.enabledKey = enabledKey
        self.clock = clock
        self.monitor = monitor ?? EventTapHotkeyMonitor(identity: identity)
        self.identity = identity
        isEnabled = preferences.bool(enabledKey)
        for hotkey in hotkeys {
            if let stored = preferences.string(hotkey.preferenceKey).flatMap(KeyboardShortcutSpec.init(encoded:)) {
                shortcuts[hotkey.id] = stored
            }
        }
    }

    public var isTrusted: Bool {
        monitor.isTrusted
    }

    /// The user's shortcut for a hotkey, or its default.
    public func shortcut(for id: ID) -> KeyboardShortcutSpec {
        if let stored = shortcuts[id] {
            return stored
        }
        guard let hotkey = hotkeys.first(where: { $0.id == id }) else {
            preconditionFailure("No hotkey with id \(id)")
        }
        return hotkey.defaultShortcut
    }

    /// Persists the shortcut under the hotkey's preference key and rebinds.
    public func setShortcut(_ shortcut: KeyboardShortcutSpec, for id: ID) {
        guard let hotkey = hotkeys.first(where: { $0.id == id }) else {
            preconditionFailure("No hotkey with id \(id)")
        }
        shortcuts[id] = shortcut
        preferences.set(shortcut.encoded, for: hotkey.preferenceKey)
        update()
    }

    /// Persists the setting. Turning on shows the Accessibility prompt when
    /// access is missing, which also creates the entry in System Settings.
    public func setEnabled(_ isEnabled: Bool) {
        self.isEnabled = isEnabled
        preferences.set(isEnabled, for: enabledKey)
        if isEnabled {
            requestAccessIfNeeded()
        }
        update()
    }

    /// While the recorder listens, the monitor must not swallow the keys
    /// being recorded.
    public func setRecording(_ isRecording: Bool) {
        monitor.isSuspended = isRecording
    }

    /// Shows the system prompt only when access is missing.
    public func requestAccessIfNeeded() {
        if !monitor.isTrusted {
            monitor.requestAccess()
        }
    }

    /// Starts or stops the monitor to match the settings: bindings when the
    /// hotkeys are on and active, the interceptor whenever one is set. When
    /// the monitor cannot start for want of the Accessibility grant, records
    /// why and keeps checking for it so the hotkeys work the moment it is
    /// given. Any other failure is recorded and left for the next explicit
    /// change; retrying it on a clock would only fail the same way.
    public func update() {
        hasStarted = true
        cancelAccessRecheck()
        let wantsHotkeys = isEnabled && isActive
        let wantsInterceptor = mediaKeyInterceptor != nil
        guard wantsHotkeys || wantsInterceptor else {
            monitor.stop()
            monitor.mediaKeyInterceptor = nil
            problem = nil
            return
        }
        monitor.mediaKeyInterceptor = mediaKeyInterceptor
        let bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)] =
            wantsHotkeys ? hotkeys.map { (shortcut(for: $0.id), $0.action) } : []
        monitor.stop()
        switch monitor.start(bindings: bindings) {
        case .running:
            problem = nil
        case .needsAccessibilityAccess:
            problem =
                "\(identity.name) needs Accessibility access to see the keys while other apps are active. "
                + "Turn \(identity.name) on under Privacy & Security › Accessibility; "
                + "if it is already on, remove it and add it again."
            scheduleAccessRecheck()
        case .failed(let reason):
            problem = reason
        }
    }

    public func stop() {
        cancelAccessRecheck()
        monitor.stop()
        monitor.mediaKeyInterceptor = nil
    }

    private func cancelAccessRecheck() {
        accessRecheckTask?.cancel()
        accessRecheckTask = nil
    }

    /// Polls for the grant while the user is in System Settings, and calls
    /// `update()` only once `isTrusted` has flipped from what it was when the
    /// poll began, so a start that fails while already trusted cannot loop.
    private func scheduleAccessRecheck() {
        let clock = clock
        let wasTrusted = monitor.isTrusted
        accessRecheckTask = Task { [weak self] in
            for _ in 0..<Self.accessRecheckAttempts {
                try? await clock.sleep(for: Self.accessRecheckInterval)
                guard let self, !Task.isCancelled else { return }
                if monitor.isTrusted != wasTrusted {
                    update()
                    return
                }
            }
        }
    }
}
