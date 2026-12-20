import AppKit
import Foundation

/// The Privacy & Security › Accessibility pane, where the user grants the
/// access the event tap needs.
public enum AccessibilitySettings {
    /// The deep link System Settings opens the pane from.
    public static let url = URL(
        string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!

    @MainActor
    public static func open() {
        NSWorkspace.shared.open(url)
    }
}
