import AppKit
import ApplicationServices
import BarKit
import CoreGraphics
import OSLog

/// Watches for the bound shortcuts system-wide with a CoreGraphics event tap,
/// the only way to see the media keys while another app is frontmost. Matched
/// events are swallowed so macOS does not also act on them. Needs the
/// Accessibility grant, so `start` refuses until `isTrusted`.
@MainActor
public final class EventTapHotkeyMonitor: HotkeyMonitoring {
    public var isSuspended = false
    public var mediaKeyInterceptor: (@MainActor (MediaKey) -> Bool)?

    private var tap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)] = []
    /// The media keys whose key-down was swallowed and whose key-up has not
    /// arrived yet. A key-up is swallowed exactly when its key-down was, so
    /// the foreground app never sees half a press even if the interceptor
    /// would answer differently by the time the key comes up.
    private var swallowedMediaKeyDowns: Set<MediaKey> = []
    private let logger: Logger

    /// `NX_SYSDEFINED`, the event type that carries the media keys. It is the
    /// one undocumented constant in the kit: `CGEventType` has no case for
    /// it, yet a tap must ask for it by number to receive those keys at all.
    /// It lives here and nowhere else.
    private static let systemDefinedEventType = CGEventType(rawValue: 14)

    public init(identity: AppIdentity) {
        logger = identity.logger(category: "hotkeys")
    }

    /// A running tap retains this monitor (see `start`), so the deinitialiser
    /// can only run once the tap is gone; this is the safety net for a
    /// monitor released without ever starting, and documents the order.
    isolated deinit {
        stop()
    }

    public var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    public func requestAccess() {
        // The value of kAXTrustedCheckOptionPrompt; the global itself is not
        // concurrency-safe to reference under Swift 6.
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    public func start(bindings: [(KeyboardShortcutSpec, @MainActor () -> Void)]) -> HotkeyStartResult {
        self.bindings = bindings
        if tap != nil {
            return .running
        }
        guard isTrusted else {
            return .needsAccessibilityAccess
        }
        guard let systemDefined = Self.systemDefinedEventType else {
            return .failed("This macOS does not report system-defined key events.")
        }

        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << systemDefined.rawValue)
        // The tap owns the monitor until it is stopped: its refcon holds a
        // retained reference that `stop` releases after invalidating the
        // tap. A monitor an owner lets go of without stopping therefore
        // keeps running rather than leaving the callback a dangling pointer.
        let userInfo = Unmanaged.passRetained(self).toOpaque()
        guard
            let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .defaultTap,
                eventsOfInterest: CGEventMask(mask),
                callback: { _, type, event, userInfo in
                    guard let userInfo else { return Unmanaged.passUnretained(event) }
                    let monitor = Unmanaged<EventTapHotkeyMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                    // The tap's run-loop source lives on the main run loop, so
                    // the callback already runs on the main thread.
                    let swallow = MainActor.assumeIsolated {
                        monitor.handle(type: type, event: event)
                    }
                    return swallow ? nil : Unmanaged.passUnretained(event)
                },
                userInfo: userInfo
            )
        else {
            Unmanaged<EventTapHotkeyMonitor>.fromOpaque(userInfo).release()
            return .failed(
                "macOS refused the keyboard event tap. Check Accessibility and Input Monitoring in Privacy & Security.")
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        runLoopSource = source
        logger.notice("Global hotkeys active with \(bindings.count) binding(s)")
        return .running
    }

    public func stop() {
        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
            if let runLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), runLoopSource, .commonModes)
            }
            // Balances the retain `start` handed the tap. Everything runs on
            // the main thread and the tap is invalidated, so no callback can
            // reach the monitor after this.
            Unmanaged.passUnretained(self).release()
            logger.notice("Global hotkeys stopped")
        }
        tap = nil
        runLoopSource = nil
        bindings = []
        swallowedMediaKeyDowns = []
    }

    /// Returns `true` when the event must be swallowed.
    private func handle(type: CGEventType, event: CGEvent) -> Bool {
        // macOS switches a tap off when its callback is slow or the user
        // holds a key through a modal drag; switch it back on and let the
        // event through.
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return false
        }
        guard !isSuspended else { return false }
        let modifiers = NSEvent.ModifierFlags(rawValue: UInt(event.flags.rawValue))
        if type == .keyDown {
            return handleKeyDown(event: event, modifiers: modifiers)
        }
        guard let nsEvent = NSEvent(cgEvent: event), let (mediaKey, isDown) = MediaKey.mediaKeyEvent(from: nsEvent)
        else { return false }
        return handleMediaKey(mediaKey, isDown: isDown, modifiers: modifiers)
    }

    private func handleKeyDown(event: CGEvent, modifiers: NSEvent.ModifierFlags) -> Bool {
        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))
        // A held key repeats; the action runs once and the repeats are
        // swallowed so the foreground app does not receive them either.
        guard event.getIntegerValueField(.keyboardEventAutorepeat) == 0 else {
            return bindings.contains { $0.0.matches(keyCode: keyCode, modifiers: modifiers) }
        }
        for (shortcut, action) in bindings where shortcut.matches(keyCode: keyCode, modifiers: modifiers) {
            action()
            return true
        }
        return false
    }

    private func handleMediaKey(_ mediaKey: MediaKey, isDown: Bool, modifiers: NSEvent.ModifierFlags) -> Bool {
        guard isDown else {
            // The key-up follows its key-down, whatever the interceptor or
            // the modifiers say now.
            return swallowedMediaKeyDowns.remove(mediaKey) != nil
        }
        let isPlain = modifiers.intersection(KeyboardShortcutSpec.relevantModifiers).isEmpty
        if isPlain, let mediaKeyInterceptor, mediaKeyInterceptor(mediaKey) {
            swallowedMediaKeyDowns.insert(mediaKey)
            return true
        }
        for (shortcut, action) in bindings where shortcut.matches(mediaKey: mediaKey, modifiers: modifiers) {
            action()
            swallowedMediaKeyDowns.insert(mediaKey)
            return true
        }
        return false
    }
}
