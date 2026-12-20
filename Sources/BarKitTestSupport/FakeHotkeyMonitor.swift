import AppKit
import BarKit
import BarKitHotkeys

/// A hotkey monitor driven by hand: remembers its bindings, counts starts,
/// stops, and access requests, and lets a test press keys to see which
/// binding runs. `start` answers `needsAccessibilityAccess` while
/// `isTrusted` is off, and `startResult` otherwise, like the real tap.
@MainActor
public final class FakeHotkeyMonitor: HotkeyMonitoring {
    public var isTrusted: Bool
    public var isSuspended = false
    public var mediaKeyInterceptor: (@MainActor (MediaKey) -> Bool)?
    /// What `start` answers once the process is trusted.
    public var startResult: HotkeyStartResult = .running
    public private(set) var bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)] = []
    public private(set) var startCount = 0
    public private(set) var stopCount = 0
    public private(set) var accessRequests = 0
    /// Whether the last `start` succeeded and no `stop` has followed.
    public private(set) var isRunning = false

    public init(isTrusted: Bool = true) {
        self.isTrusted = isTrusted
    }

    /// The shortcuts currently bound, in binding order.
    public var boundShortcuts: [KeyboardShortcutSpec] {
        bindings.map(\.0)
    }

    public func requestAccess() {
        accessRequests += 1
    }

    public func start(bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)]) -> HotkeyStartResult {
        startCount += 1
        self.bindings = bindings
        guard isTrusted else {
            isRunning = false
            return .needsAccessibilityAccess
        }
        isRunning = startResult == .running
        return startResult
    }

    public func stop() {
        stopCount += 1
        bindings = []
        isRunning = false
    }

    /// Simulates a key press while the monitor runs. Runs the first matching
    /// binding and returns whether one matched (the press was swallowed).
    /// Nothing matches while suspended or stopped.
    @discardableResult
    public func press(keyCode: UInt16, modifiers: NSEvent.ModifierFlags = []) -> Bool {
        guard isRunning, !isSuspended else { return false }
        for (shortcut, action) in bindings where shortcut.matches(keyCode: keyCode, modifiers: modifiers) {
            action()
            return true
        }
        return false
    }

    /// Simulates an unmodified media key press, the key-down and its key-up
    /// together: the interceptor sees the key-down first, then the bindings,
    /// and the key-up is swallowed with it and runs nothing, as in the real
    /// tap. Returns whether the press was swallowed.
    @discardableResult
    public func press(mediaKey: MediaKey) -> Bool {
        guard isRunning, !isSuspended else { return false }
        if let mediaKeyInterceptor, mediaKeyInterceptor(mediaKey) {
            return true
        }
        for (shortcut, action) in bindings where shortcut.matches(mediaKey: mediaKey, modifiers: []) {
            action()
            return true
        }
        return false
    }
}
