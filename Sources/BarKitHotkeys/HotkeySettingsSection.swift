import BarKit
import Foundation
import SwiftUI

/// The hotkeys block of an expanded Settings section: the on/off switch, a
/// recorder per hotkey while the hotkeys are on and active, and the
/// Accessibility note with a button to the right pane when the monitor
/// cannot see the keys.
public struct HotkeySettingsSection<ID: Hashable & Sendable>: View {
    private let coordinator: HotkeyCoordinator<ID>
    private let title: String
    private let description: String?
    private let allowedMediaKeys: Set<MediaKey>
    private let isEnabledRowDisabled: Bool

    /// - Parameters:
    ///   - title: The switch's label; "Hotkeys" unless the app says what
    ///     the keys do, such as "Brightness hotkeys".
    ///   - allowedMediaKeys: The media keys the recorders accept, so an app
    ///     cannot be made to swallow keys it has no business with. None by
    ///     default.
    ///   - isEnabledRowDisabled: Greys the switch out while another mode
    ///     owns the keys, alongside `coordinator.isActive = false`.
    public init(
        coordinator: HotkeyCoordinator<ID>,
        title: String = "Hotkeys",
        description: String? = nil,
        allowedMediaKeys: Set<MediaKey> = [],
        isEnabledRowDisabled: Bool = false
    ) {
        self.coordinator = coordinator
        self.title = title
        self.description = description
        self.allowedMediaKeys = allowedMediaKeys
        self.isEnabledRowDisabled = isEnabledRowDisabled
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.settingSpacing) {
            SettingRow(title: title, description: description, isOn: isEnabled)
                .disabled(isEnabledRowDisabled)

            if coordinator.isEnabled && coordinator.isActive {
                ForEach(coordinator.hotkeys, id: \.id) { hotkey in
                    ShortcutRecorderField(
                        title: hotkey.title,
                        shortcut: coordinator.shortcut(for: hotkey.id),
                        allowedMediaKeys: allowedMediaKeys,
                        onChange: { coordinator.setShortcut($0, for: hotkey.id) },
                        onRecordingChanged: { coordinator.setRecording($0) }
                    )
                }

                if let problem = coordinator.problem {
                    MenuNote(problem)
                    Button {
                        AccessibilitySettings.open()
                    } label: {
                        Text(verbatim: "Open Accessibility Settings")
                    }
                    .controlSize(.small)
                    .accessibilityHint(Text(verbatim: "Opens Privacy & Security in System Settings"))
                }
            }
        }
    }

    private var isEnabled: Binding<Bool> {
        Binding(
            get: { coordinator.isEnabled },
            set: { coordinator.setEnabled($0) }
        )
    }
}

/// The hotkeys a preview app offers; the enum is both the hotkey id and the
/// preference key its shortcut is stored under.
private enum PreviewHotkey: String, DefaultsKey {
    case brighter = "brighterShortcut"
    case dimmer = "dimmerShortcut"
}

@MainActor
private func previewCoordinator(
    isTrusted: Bool, isEnabled: Bool, isActive: Bool = true
) -> HotkeyCoordinator<PreviewHotkey> {
    let defaults = UserDefaults(suiteName: "BarKitHotkeys.preview.\(UUID().uuidString)") ?? .standard
    let coordinator = HotkeyCoordinator(
        hotkeys: [
            Hotkey(
                id: PreviewHotkey.brighter,
                title: "Brighter",
                preferenceKey: PreviewHotkey.brighter,
                defaultShortcut: KeyboardShortcutSpec(key: .mediaKey(.brightnessUp), modifiers: [.command, .option]),
                action: {}
            ),
            Hotkey(
                id: PreviewHotkey.dimmer,
                title: "Dimmer",
                preferenceKey: PreviewHotkey.dimmer,
                defaultShortcut: KeyboardShortcutSpec(key: .mediaKey(.brightnessDown), modifiers: [.command, .option]),
                action: {}
            ),
        ],
        preferences: Preferences(defaults: defaults),
        monitor: PreviewHotkeyMonitor(isTrusted: isTrusted),
        identity: AppIdentity(name: "Preview App", bundleIdentifier: "com.example.barkit").previewIdentity
    )
    coordinator.isActive = isActive
    coordinator.setEnabled(isEnabled)
    return coordinator
}

#Preview("Off") {
    HotkeySettingsSection(coordinator: previewCoordinator(isTrusted: true, isEnabled: false))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("On and trusted") {
    HotkeySettingsSection(
        coordinator: previewCoordinator(isTrusted: true, isEnabled: true),
        title: "Brightness hotkeys",
        description: "Change the display's brightness from any app.",
        allowedMediaKeys: [.brightnessUp, .brightnessDown]
    )
    .frame(width: MenuTheme.Metrics.width)
    .padding()
}

#Preview("Needs Accessibility access") {
    HotkeySettingsSection(coordinator: previewCoordinator(isTrusted: false, isEnabled: true))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Another mode owns the keys") {
    HotkeySettingsSection(
        coordinator: previewCoordinator(isTrusted: true, isEnabled: true, isActive: false),
        isEnabledRowDisabled: true
    )
    .frame(width: MenuTheme.Metrics.width)
    .padding()
}
