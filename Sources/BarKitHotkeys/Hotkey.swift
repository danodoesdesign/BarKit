import BarKit

/// One system-wide shortcut an app offers: what the recorder calls it, where
/// the user's choice is stored, what it is until they choose, and what it
/// does. The app names its hotkeys with an enum and passes one `Hotkey` per
/// case to `HotkeyCoordinator`.
public struct Hotkey<ID: Hashable & Sendable>: Sendable {
    public var id: ID
    /// The recorder field's title, such as "Brighter".
    public var title: String
    /// The preference the user's shortcut is stored under, as its encoded
    /// string. Unset means `defaultShortcut`.
    public var preferenceKey: any DefaultsKey
    public var defaultShortcut: KeyboardShortcutSpec
    /// Runs on the main actor when the shortcut is pressed.
    public var action: @MainActor () -> Void

    public init(
        id: ID,
        title: String,
        preferenceKey: any DefaultsKey,
        defaultShortcut: KeyboardShortcutSpec,
        action: @escaping @MainActor () -> Void
    ) {
        self.id = id
        self.title = title
        self.preferenceKey = preferenceKey
        self.defaultShortcut = defaultShortcut
        self.action = action
    }
}
