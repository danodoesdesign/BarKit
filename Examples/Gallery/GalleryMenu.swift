import BarKit
import BarKitHotkeys
import SwiftUI

/// The reference menu: one `MenuPanel` that uses every component in the kit,
/// backed by `GalleryModel`. The example app shows it live; `RenderGallery`
/// screenshots it in every `GalleryState`.
///
/// `state` only seeds what a state cannot reach through the model: which
/// accordions and trays start open. Pass `nil` in the app so they start
/// closed.
public struct GalleryMenu: View {
    @Bindable private var model: GalleryModel
    private let state: GalleryState?

    public init(model: GalleryModel, state: GalleryState? = nil) {
        self.model = model
        self.state = state
    }

    public var body: some View {
        MenuPanel {
            header
        } hero: {
            if model.showMeter {
                LevelMeterRow(
                    level: { model.level },
                    isLive: model.isMetering,
                    isEnabled: model.isConnected,
                    help: "Listening while the menu is open",
                    accessibilityLabel: "Level",
                    fixedSamples: model.previewSamples,
                    onAppear: { model.startMetering() },
                    onDisappear: { model.stopMetering() }
                )
            } else {
                BrightnessSlider(
                    value: $model.brightness,
                    in: 0...100,
                    isEnabled: model.isConnected,
                    stepHelp: "Step by 10%. Right-click for presets.",
                    onStep: { model.nudgeBrightness($0) },
                    onCommit: { model.commitBrightness() },
                    onPreset: { model.applyBrightnessPreset($0) }
                )
            }
        } sections: {
            modules
            connections
            settings
        } footer: {
            MenuFooterView(
                appName: model.identity.name,
                onRefresh: { model.refresh() },
                onQuit: { model.quit() }
            )
        } takeover: {
            if model.flowStep != nil {
                GalleryFlow(model: model)
            }
        }
    }

    // MARK: Header

    private var header: some View {
        MenuHeaderView(
            title: model.deviceName,
            alternateTitle: model.technicalName,
            status: model.statusText,
            isError: model.errorMessage != nil,
            isBusy: model.gate.isWorking,
            busyText: model.gate.activity?.statusText
        ) {
            HelpButton(help: "About this device. Click for details.", accessibilityLabel: "About this device") {
                dismiss in
                VStack(alignment: .leading, spacing: MenuTheme.Metrics.flowSpacing) {
                    Text(verbatim: "Is this right?")
                        .bold()
                    Text(
                        verbatim:
                            "This device was recognised by its name. If the controls do not match what you see, refresh and check the cable."
                    )
                    .fixedSize(horizontal: false, vertical: true)
                    HStack {
                        Spacer()
                        Button(action: dismiss) { Text(verbatim: "Close") }
                    }
                    .controlSize(.small)
                }
            }
        }
    }

    // MARK: Modules

    private var modules: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.sectionSpacing) {
            ControlModulesView(expandedModule: $model.expandedModule) {
                ControlModule(
                    GalleryModule.arrangement,
                    title: "Arrangement",
                    status: model.arrangement.title,
                    systemImage: "rectangle.on.rectangle",
                    accessibilityHint: "Shows the four positions"
                )
                ControlModule(
                    GalleryModule.rotation,
                    title: "Rotation",
                    status: model.rotation.title,
                    systemImage: "rectangle.portrait.rotate",
                    accessibilityHint: "Shows the four rotations"
                )
                ToggleControlModule(
                    title: "Auto-rotate",
                    status: model.autoRotate ? "On" : "Off",
                    systemImage: "arrow.triangle.2.circlepath",
                    isOn: $model.autoRotate
                )
            } tray: { module in
                GlassPanel {
                    tray(for: module)
                }
            }
            .disabled(!model.isConnected)

            if let problem = model.arrangementProblem {
                MenuNote(problem, style: .error)
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
            } else if !model.isConnected {
                MenuNote("Arrangement and rotation need a connected device.")
                    .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
            }
        }
    }

    @ViewBuilder
    private func tray(for module: GalleryModule) -> some View {
        switch module {
        case .arrangement:
            ModuleOptionPicker(
                options: GalleryArrangement.allCases,
                selection: model.arrangement,
                title: { $0.title },
                systemImage: { $0.systemImage },
                accessibilityLabel: { "Place the display \($0.title.lowercased()) the main display" },
                onSelect: { model.arrangement = $0 }
            )
        case .rotation:
            ModuleOptionPicker(
                options: GalleryRotation.allCases,
                selection: model.rotation,
                title: { $0.title },
                systemImage: { _ in "display" },
                iconRotation: { .degrees(Double($0.rawValue)) },
                accessibilityLabel: { "Rotate \($0.rawValue) degrees" },
                onSelect: { model.rotation = $0 }
            )
        }
    }

    // MARK: Connections

    private var connections: some View {
        MenuAccordion(title: "Connections", initiallyExpanded: state?.connectionsExpanded ?? false) {
            ExpandableSettingRow(
                title: "Follow the level",
                description: "The display follows the level while this menu is open.",
                isOn: $model.followsLevel,
                initiallyExpanded: state?.helpExpanded ?? false
            ) {
                VStack(alignment: .leading, spacing: MenuTheme.Metrics.flowSpacing) {
                    Text(
                        verbatim:
                            "While this is on, the display's brightness tracks the level. Press the shortcut to hold it where it is."
                    )
                    .font(MenuTheme.Typography.description)
                    .fixedSize(horizontal: false, vertical: true)
                    ShortcutRecorderField(title: "Hold shortcut", shortcut: model.shortcut) { model.shortcut = $0 }
                }
            }
            .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
        }
    }

    // MARK: Settings

    private var settings: some View {
        MenuAccordion(initiallyExpanded: state?.settingsExpanded ?? false) {
            SettingsStack {
                VStack(spacing: 0) {
                    MenuActionRow("Calibrate…") { model.beginFlow() }
                    MenuActionRow("Set the level…") { model.beginSingleStepFlow() }
                }
                HotkeySettingsSection(
                    coordinator: model.hotkeys, description: "Step the brightness from any app.",
                    allowedMediaKeys: [.brightnessUp, .brightnessDown])
                MenuBarIconPicker(
                    presets: model.presetSymbols,
                    current: model.menuBarSymbol,
                    apply: { model.setMenuBarSymbol(from: $0) }
                )
                VStack(alignment: .leading, spacing: MenuTheme.Metrics.settingSpacing) {
                    LaunchAtLoginRow(controller: model.loginItem)
                    SettingRow(title: "Keep arrangement after rotation", isOn: $model.keepArrangement)
                    ShowOnlyWhileConnectedRow(
                        presence: model.presence,
                        deviceNoun: "the display",
                        appName: model.identity.name
                    )
                    SettingRow(
                        title: "Show the level instead of brightness",
                        description: "Listens while this menu is open.",
                        isOn: $model.showMeter
                    )
                }
            }
        }
    }
}

#Preview("Connected") {
    GalleryMenu(model: .preview(.connected), state: .connected)
        .padding()
}

#Preview("Disconnected") {
    GalleryMenu(model: .preview(.disconnected), state: .disconnected)
        .padding()
}

#Preview("Module tray open") {
    GalleryMenu(model: .preview(.moduleTrayOpen), state: .moduleTrayOpen)
        .padding()
}

#Preview("Settings with help tray") {
    GalleryMenu(model: .preview(.settingsWithHelpTray), state: .settingsWithHelpTray)
        .padding()
}

#Preview("Flow step two") {
    GalleryMenu(model: .preview(.flowStepTwo), state: .flowStepTwo)
        .padding()
}
