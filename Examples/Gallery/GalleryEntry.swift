import BarKit

/// One line of the gallery catalogue: which public component a state shows.
/// The completeness test checks that every public view is named by at least
/// one entry, so a component cannot ship without a screenshot.
public struct GalleryEntry: Identifiable, Sendable {
    /// A kebab-case name, unique across the catalogue.
    public let id: String
    /// The kit type the entry demonstrates, spelled as in `Sources/BarKit`.
    public let component: String
    /// The gallery state that renders it.
    public let state: GalleryState

    public init(id: String, component: String, state: GalleryState) {
        self.id = id
        self.component = component
        self.state = state
    }
}

/// Every component the gallery covers, and the state that shows it.
public enum GalleryCatalogue {
    public static let entries: [GalleryEntry] = [
        // Layout
        GalleryEntry(id: "menu-panel", component: "MenuPanel", state: .connected),
        GalleryEntry(id: "menu-panel-takeover", component: "MenuPanel", state: .flowStepOne),
        GalleryEntry(id: "settings-stack", component: "SettingsStack", state: .settingsExpanded),
        GalleryEntry(id: "menu-divider", component: "MenuDivider", state: .connected),

        // Header
        GalleryEntry(id: "menu-header", component: "MenuHeaderView", state: .connected),
        GalleryEntry(id: "menu-header-busy", component: "MenuHeaderView", state: .busy),
        GalleryEntry(id: "menu-header-error", component: "MenuHeaderView", state: .error),
        GalleryEntry(id: "help-button", component: "HelpButton", state: .connected),

        // Hero controls
        GalleryEntry(id: "menu-viewport", component: "MenuViewport", state: .deviceShelf),
        GalleryEntry(id: "sound-choice-row", component: "SoundChoiceRow", state: .deviceShelf),
        GalleryEntry(id: "shortcut-trigger-picker", component: "ShortcutTriggerPicker", state: .shelfTriggers),
        GalleryEntry(id: "device-shelf", component: "DeviceShelf", state: .deviceShelf),
        GalleryEntry(id: "device-heading", component: "DeviceHeading", state: .deviceShelf),
        GalleryEntry(id: "device-press-badge", component: "DevicePressBadge", state: .deviceShelf),
        GalleryEntry(id: "bluetooth-button", component: "BluetoothButton", state: .deviceShelf),
        GalleryEntry(id: "shortcut-assignment-row", component: "ShortcutAssignmentRow", state: .deviceShelf),
        GalleryEntry(id: "device-shortcut-picker", component: "DeviceShortcutPicker", state: .deviceShelf),
        GalleryEntry(id: "brightness-slider", component: "BrightnessSlider", state: .connected),
        GalleryEntry(id: "brightness-slider-receded", component: "BrightnessSlider", state: .disconnected),
        GalleryEntry(id: "track-icon-button", component: "TrackIconButton", state: .connected),
        GalleryEntry(id: "level-meter-row", component: "LevelMeterRow", state: .meterLive),
        GalleryEntry(id: "level-history-bars", component: "LevelHistoryBars", state: .meterLive),

        GalleryEntry(id: "grid-section", component: "GridSection", state: .stageConnected),
        GalleryEntry(id: "dot-grid", component: "DotGrid", state: .stageConnected),
        GalleryEntry(id: "device-stage", component: "DeviceStage", state: .stageConnected),
        GalleryEntry(id: "device-stage-ghost", component: "DeviceStage", state: .stageGhost),

        // Sections
        GalleryEntry(id: "control-modules", component: "ControlModulesView", state: .connected),
        GalleryEntry(id: "control-modules-receded", component: "ControlModulesView", state: .disconnected),
        GalleryEntry(id: "control-modules-tray", component: "ControlModulesView", state: .moduleTrayOpen),
        GalleryEntry(id: "control-module", component: "ControlModule", state: .moduleTrayOpen),
        GalleryEntry(id: "control-module-label", component: "ControlModuleLabel", state: .moduleTrayOpen),
        GalleryEntry(id: "toggle-control-module", component: "ToggleControlModule", state: .connected),
        GalleryEntry(id: "module-option-picker", component: "ModuleOptionPicker", state: .moduleTrayOpen),
        GalleryEntry(id: "module-option-button", component: "ModuleOptionButton", state: .moduleTrayOpen),
        GalleryEntry(id: "glass-panel", component: "GlassPanel", state: .moduleTrayOpen),
        GalleryEntry(id: "menu-note", component: "MenuNote", state: .disconnected),
        GalleryEntry(id: "menu-note-error", component: "MenuNote", state: .error),
        GalleryEntry(id: "menu-accordion", component: "MenuAccordion", state: .settingsExpanded),
        GalleryEntry(id: "menu-accordion-connections", component: "MenuAccordion", state: .settingsWithHelpTray),

        // Rows
        GalleryEntry(id: "expandable-setting-row", component: "ExpandableSettingRow", state: .settingsWithHelpTray),
        GalleryEntry(id: "shortcut-recorder-field", component: "ShortcutRecorderField", state: .settingsWithHelpTray),
        GalleryEntry(id: "menu-action-row", component: "MenuActionRow", state: .settingsExpanded),
        GalleryEntry(id: "menu-bar-icon-picker", component: "MenuBarIconPicker", state: .settingsExpanded),
        GalleryEntry(id: "menu-bar-icon-picker-custom", component: "MenuBarIconPicker", state: .iconPickerCustom),
        GalleryEntry(id: "icon-choice-button", component: "IconChoiceButton", state: .settingsExpanded),
        GalleryEntry(id: "launch-at-login-row", component: "LaunchAtLoginRow", state: .settingsExpanded),
        GalleryEntry(
            id: "show-only-while-connected-row", component: "ShowOnlyWhileConnectedRow", state: .settingsExpanded),
        GalleryEntry(id: "setting-row", component: "SettingRow", state: .settingsExpanded),
        GalleryEntry(id: "hotkey-settings-section", component: "HotkeySettingsSection", state: .hotkeysEnabled),
        GalleryEntry(
            id: "hotkey-settings-section-needs-access", component: "HotkeySettingsSection", state: .hotkeysNeedAccess),

        // Footer
        GalleryEntry(id: "menu-footer", component: "MenuFooterView", state: .connected),

        // Flows
        GalleryEntry(id: "menu-flow-step-one", component: "MenuFlowView", state: .flowStepOne),
        GalleryEntry(id: "menu-flow-step-two", component: "MenuFlowView", state: .flowStepTwo),
        GalleryEntry(id: "menu-flow-problem", component: "MenuFlowView", state: .flowStepProblem),
        GalleryEntry(id: "menu-flow-busy", component: "MenuFlowView", state: .flowBusy),
        GalleryEntry(id: "menu-flow-single-step", component: "MenuFlowView", state: .singleStepFlow),
        GalleryEntry(id: "menu-flow-done", component: "MenuFlowDone", state: .flowDone),
        GalleryEntry(id: "track-icon", component: "TrackIcon", state: .flowStepOne),
        GalleryEntry(id: "menu-step-row", component: "MenuStepRow", state: .checklist),

        // Errors
        GalleryEntry(id: "menu-error-card", component: "MenuErrorCard", state: .errorCard),
        GalleryEntry(id: "menu-error-card-details", component: "MenuErrorCard", state: .errorCardDetails),
        GalleryEntry(id: "menu-error-details", component: "MenuErrorDetails", state: .errorCardDetails),
        GalleryEntry(id: "menu-copy-button", component: "MenuCopyButton", state: .errorCardDetails),
    ]
}
