import BarKit

/// The menu's states, as the gallery shows them: each is one PNG pair from
/// `RenderGallery` (the raw value is the file name) and one configuration of
/// `GalleryModel.preview(_:)`. Together they exercise every public component
/// in the kit; `GalleryCatalogue` says which state shows which.
public enum GalleryState: String, CaseIterable, Sendable {
    /// The everyday menu: device connected, slider live, sections collapsed.
    case connected
    /// Nothing attached: the slider recedes and the modules go quiet.
    case disconnected
    /// A refresh in flight: spinner and activity text in the header.
    case busy
    /// The device stopped answering: red status and an error note.
    case error
    /// The level meter as the hero, mid-sentence.
    case meterLive
    /// The device in 3D on the grid, connected and turning.
    case stageConnected
    /// A wired device and a Bluetooth remote sharing the full width.
    case deviceShelf, shelfTriggers
    /// Nothing attached: the device is a ghost on the grid.
    case stageGhost
    /// The arrangement tray open under its module.
    case moduleTrayOpen
    /// The Settings accordion open with every row.
    case settingsExpanded
    /// Settings open and, above it, the Connections row's help tray open.
    case settingsWithHelpTray
    /// Settings open with a symbol that is not one of the presets.
    case iconPickerCustom
    /// Settings open with global hotkeys on and their recorders showing.
    case hotkeysEnabled
    /// Hotkeys on but Accessibility access missing: the problem and its button.
    case hotkeysNeedAccess
    /// The calibration flow, step one of two.
    case flowStepOne
    /// Step two, with the note about what step one saved.
    case flowStepTwo
    /// Step two refused: the quiet problem under the slider.
    case flowStepProblem
    /// Step two while the save is being written.
    case flowBusy
    /// The end of the flow.
    case flowDone
    /// A single-step flow: no step label and no Cancel.
    case singleStepFlow
    /// An error lying over the menu, waiting for someone to close it.
    case errorCard
    /// The same error with its original words open.
    case errorCardDetails
    /// A checklist in the takeover slot: one step done, one next, one later.
    case checklist

    /// Whether the Settings accordion starts expanded in this state.
    public var settingsExpanded: Bool {
        switch self {
        case .settingsExpanded, .settingsWithHelpTray, .iconPickerCustom, .hotkeysEnabled, .hotkeysNeedAccess:
            true
        default:
            false
        }
    }

    /// Whether the Connections accordion starts expanded in this state.
    public var connectionsExpanded: Bool {
        self == .settingsWithHelpTray
    }

    /// Whether the Connections row's explanatory tray starts open.
    public var helpExpanded: Bool {
        self == .settingsWithHelpTray
    }

    /// Which module tray starts open in this state.
    public var expandedModule: GalleryModule? {
        self == .moduleTrayOpen ? .arrangement : nil
    }
}
