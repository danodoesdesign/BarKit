import BarKit

/// What starting a hotkey monitor came to.
public enum HotkeyStartResult: Equatable, Sendable {
    case running
    /// The process is not trusted for Accessibility, so nothing was installed.
    case needsAccessibilityAccess
    case failed(String)
}

/// The system-touching half of global hotkeys: watches the keyboard while
/// other apps are frontmost and runs the binding a press matches.
/// `EventTapHotkeyMonitor` is the real one; tests and previews use a fake.
@MainActor
public protocol HotkeyMonitoring: AnyObject {
    /// Whether macOS lets this process see keys while other apps are active.
    var isTrusted: Bool { get }
    /// While set, every key passes through untouched, so a shortcut being
    /// recorded is neither swallowed nor acted on.
    var isSuspended: Bool { get set }
    /// Sees every unmodified media key-down before the bindings do. Return
    /// `true` to swallow the press so macOS and the foreground app never see
    /// it; the matching key-up is then swallowed too, without asking again.
    /// `nil` means the monitor never intercepts. A press with ⌃⌥⇧⌘ held
    /// skips the interceptor and can only match a binding.
    var mediaKeyInterceptor: (@MainActor (MediaKey) -> Bool)? { get set }
    /// Shows the system prompt that sends the user to Privacy & Security.
    func requestAccess()
    /// Installs the monitor with these bindings, replacing any earlier ones.
    func start(bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)]) -> HotkeyStartResult
    func stop()
}
