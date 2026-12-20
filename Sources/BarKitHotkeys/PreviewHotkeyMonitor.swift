import BarKit

/// A monitor for the kit's own previews, which cannot reach
/// `BarKitTestSupport`. Consumers use `FakeHotkeyMonitor` from there instead.
@MainActor
package final class PreviewHotkeyMonitor: HotkeyMonitoring {
    package var isTrusted: Bool
    package var isSuspended = false
    package var mediaKeyInterceptor: (@MainActor (MediaKey) -> Bool)?

    package init(isTrusted: Bool = true) {
        self.isTrusted = isTrusted
    }

    package func requestAccess() {}

    package func start(bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)]) -> HotkeyStartResult {
        isTrusted ? .running : .needsAccessibilityAccess
    }

    package func stop() {}
}
