import AppKit
import BarKit
import BarKitHotkeys
import BarKitTestSupport
import Foundation
import Observation

/// The two modules that open a tray in the gallery menu.
/// The example's two hotkeys.
public enum GalleryHotkey: Hashable, Sendable {
    case brighter, dimmer
}

/// Preference keys the example owns.
public enum GalleryKey: String, DefaultsKey {
    case brighterShortcut, dimmerShortcut
}

public enum GalleryModule: Hashable, Sendable {
    case arrangement
    case rotation
}

/// Where the fake device sits relative to the main display.
public enum GalleryArrangement: String, CaseIterable, Identifiable, Sendable {
    case above = "Above"
    case below = "Below"
    case left = "Left"
    case right = "Right"

    public var id: Self { self }

    public var title: String { rawValue }

    public var systemImage: String {
        switch self {
        case .above: "arrow.up"
        case .below: "arrow.down"
        case .left: "arrow.left"
        case .right: "arrow.right"
        }
    }
}

/// The fake device's rotation, in degrees.
public enum GalleryRotation: Int, CaseIterable, Identifiable, Sendable {
    case degrees0 = 0
    case degrees90 = 90
    case degrees180 = 180
    case degrees270 = 270

    public var id: Self { self }

    public var title: String { "\(rawValue)°" }
}

/// Where the calibration flow is. The kit never sees this enum; `GalleryFlow`
/// maps each case to a `MenuFlowStep`.
public enum GalleryFlowStep: Hashable, Sendable {
    case first
    case second
    case done
}

/// An error for the card that lies over the menu.
public struct GalleryProblem: Hashable, Sendable {
    public var title: String
    public var message: String
    public var details: String?
}

/// The example app's root model: a fake device with a name, a brightness, a
/// level that oscillates while the meter is on, two module trays, a handful
/// of settings, and a two step calibration flow. Nothing behind it touches
/// hardware, the user's preferences, or the login item, so the same model
/// backs the example app, the `#Preview`s, and `RenderGallery`.
@Observable
@MainActor
public final class GalleryModel: MenuBarAppModel {
    /// The one model the example app runs on.
    public static let shared = GalleryModel()

    public let identity: AppIdentity
    public let presence: MenuBarPresence
    public let loginItem: LoginItemController
    public let gate: OperationGate<StandardActivity>
    public let preferences: Preferences
    /// Global hotkeys on a fake monitor, so the example never installs an
    /// event tap or asks for Accessibility access.
    public let hotkeys: HotkeyCoordinator<GalleryHotkey>
    public let hotkeyMonitor = FakeHotkeyMonitor()

    // MARK: Device

    /// Whether the fake device is attached. Mirrored into `presence`.
    public var isConnected = true {
        didSet { presence.isConnected = isConnected }
    }
    public var deviceName = "Example Device"
    /// Shown while the title is clicked, like a model number.
    public var technicalName = "EXD-1700 Rev B"
    /// A fault the device reported; turns the header status red.
    public var errorMessage: String?
    /// A problem with the last arrangement change, shown under the modules.
    public var arrangementProblem: String?
    public var brightness: Double = 68
    /// The level the meter reads, 0…1.
    public var level: Float = 0
    /// Whether the meter row is on screen and listening.
    public private(set) var isMetering = false
    /// A still history for the meter, so previews and renders have bars
    /// without waiting for the oscillation; `nil` meters live.
    public var previewSamples: [Float]?

    // MARK: Modules

    public var expandedModule: GalleryModule?
    public var arrangement: GalleryArrangement = .above
    public var rotation: GalleryRotation = .degrees0
    public var autoRotate = true

    // MARK: Settings

    public var showMeter = false
    /// Shows the device in 3D above the brightness or the level.
    public var showStage = false
    public var keepArrangement = false
    public var followsLevel = true
    public var shortcut = KeyboardShortcutSpec(keyCode: 35, modifiers: [.command, .option])
    public private(set) var menuBarSymbol: MenuBarSymbol
    public let presetSymbols = ["display", "cup.and.saucer.fill", "mug.fill", "rectangle.portrait.rotate"]

    // MARK: Flow

    public private(set) var flowStep: GalleryFlowStep?
    /// Whether the running flow is the single-step "set the level" one.
    public private(set) var flowIsSingleStep = false
    public var flowProblem: String?
    public private(set) var flowBusy = false
    /// The slider inside the flow.
    public var flowLevel: Double = 50
    private var flowMaximum: Double?
    /// Whether the set-up checklist has the takeover slot.
    public var showsChecklist = false
    /// The error lying over the menu, until someone closes it.
    public var problem: GalleryProblem?

    private let clock: any Clock<Duration>
    @ObservationIgnored private var levelTask: Task<Void, Never>?

    /// - Parameters:
    ///   - defaults: Where preferences go. Isolated by default so the example
    ///     never writes into a real app's domain.
    public init(
        identity: AppIdentity = AppIdentity(name: "BarKit Example", bundleIdentifier: "org.example.review.BarKitExample"),
        defaults: UserDefaults = .isolated("GalleryModel"),
        clock: any Clock<Duration> = ContinuousClock()
    ) {
        self.identity = identity
        self.clock = clock
        let preferences = Preferences(defaults: defaults)
        self.preferences = preferences
        presence = MenuBarPresence(
            preferences: preferences, key: SharedDefaultsKey.showOnlyWhileConnected, identity: identity)
        loginItem = LoginItemController(loginItem: NullLoginItem(), identity: identity)
        gate = OperationGate(clock: clock)
        hotkeys = HotkeyCoordinator(
            hotkeys: [
                Hotkey(
                    id: .brighter, title: "Brighter", preferenceKey: GalleryKey.brighterShortcut,
                    defaultShortcut: KeyboardShortcutSpec(
                        key: .mediaKey(.brightnessUp), modifiers: [.command, .option]),
                    action: {}),
                Hotkey(
                    id: .dimmer, title: "Dimmer", preferenceKey: GalleryKey.dimmerShortcut,
                    defaultShortcut: KeyboardShortcutSpec(
                        key: .mediaKey(.brightnessDown), modifiers: [.command, .option]),
                    action: {}),
            ],
            preferences: preferences, clock: clock, monitor: hotkeyMonitor, identity: identity)
        menuBarSymbol =
            preferences.string(SharedDefaultsKey.menuBarSymbol).flatMap(MenuBarSymbol.init(encoded:))
            ?? .name("display")
        presence.isConnected = isConnected
    }

    // MARK: MenuBarAppModel

    public var statusSymbol: MenuBarSymbol {
        menuBarSymbol
    }

    /// Starts the fake level oscillating at the meter's sample rate and runs
    /// a first refresh.
    public func start() async {
        presence.isConnected = isConnected
        levelTask?.cancel()
        let clock = clock
        levelTask = Task { [weak self] in
            var phase = 0.0
            while !Task.isCancelled {
                try? await clock.sleep(for: .seconds(MenuTheme.Meter.sampleInterval))
                guard let self, !Task.isCancelled else { return }
                phase += 0.17
                // Bursts with a soft release, like a few seconds of speech.
                let burst = max(0, sin(phase)) * (0.55 + 0.45 * sin(phase * 3.7))
                level = Float(burst * burst)
            }
        }
        await performRefresh()
    }

    public func stop() {
        levelTask?.cancel()
        levelTask = nil
        level = 0
    }

    // MARK: Header and footer

    /// The status line under the device name.
    public var statusText: String {
        if let errorMessage {
            return errorMessage
        }
        return isConnected ? "Connected" : "Not connected"
    }

    /// A pretend refresh: holds the gate for a moment so the header shows
    /// its spinner, then clears any fault.
    public func refresh() {
        Task { await performRefresh() }
    }

    private func performRefresh() async {
        let clock = clock
        await gate.perform(.refreshing) {
            try? await clock.sleep(for: .milliseconds(600))
            errorMessage = nil
            arrangementProblem = nil
        }
    }

    public func quit() {
        NSApplication.shared.terminate(nil)
    }

    // MARK: Brightness and level

    /// Steps the brightness by ten in `direction` (-1 or +1).
    public func nudgeBrightness(_ direction: Double) {
        brightness = min(max(brightness + direction * 10, 0), 100)
    }

    /// Where a real app would write the value to its device.
    public func commitBrightness() {}

    public func applyBrightnessPreset(_ fraction: Double) {
        brightness = fraction * 100
    }

    public func startMetering() {
        isMetering = true
    }

    public func stopMetering() {
        isMetering = false
    }

    // MARK: Menu bar symbol

    /// Validates `input` as an SF Symbol name or pasted glyph, stores it, and
    /// reports whether it was accepted.
    public func setMenuBarSymbol(from input: String) -> Bool {
        guard let symbol = MenuBarSymbol(userInput: input) else { return false }
        menuBarSymbol = symbol
        preferences.set(symbol.encoded, for: SharedDefaultsKey.menuBarSymbol)
        return true
    }

    // MARK: Flow

    /// Begins the two step calibration.
    public func beginFlow() {
        flowIsSingleStep = false
        flowProblem = nil
        flowMaximum = nil
        flowLevel = brightness
        flowStep = .first
    }

    /// Begins the single-step flow: one slider, one Apply, no Cancel.
    public func beginSingleStepFlow() {
        flowIsSingleStep = true
        flowProblem = nil
        flowLevel = brightness
        flowStep = .first
    }

    /// The primary action: first to second, second to done (after a pretend
    /// write), then back to nothing after the confirmation dwell. A second
    /// step whose level is not below the first is refused with a problem.
    public func advanceFlow() {
        switch flowStep {
        case .first where flowIsSingleStep:
            Task { await finishFlow() }
        case .first:
            flowMaximum = flowLevel
            flowStep = .second
        case .second:
            guard let flowMaximum, flowLevel < flowMaximum else {
                flowProblem = "The level needs to be lower than it was for the maximum."
                return
            }
            flowProblem = nil
            Task { await finishFlow() }
        case .done, nil:
            break
        }
    }

    public func cancelFlow() {
        flowStep = nil
        flowProblem = nil
        flowBusy = false
    }

    private func finishFlow() async {
        let clock = clock
        flowBusy = true
        try? await clock.sleep(for: .milliseconds(500))
        flowBusy = false
        guard flowStep != nil else { return }
        brightness = flowLevel
        flowStep = .done
        try? await clock.sleep(for: MenuTheme.Motion.confirmationDwell)
        if flowStep == .done {
            flowStep = nil
        }
    }

    // MARK: Previews

    /// A model configured for one gallery state. Nothing in it runs: the level
    /// is a still history, the gate is set rather than held, and the flow sits
    /// at its step until the view is thrown away.
    public static func preview(_ state: GalleryState) -> GalleryModel {
        let model = GalleryModel(defaults: .isolated("GalleryModel.preview"))
        // A plausible few seconds of speech: bursts with a soft release.
        model.previewSamples = (0..<80).map { index in
            let t = Double(index) / 6
            let burst = max(0, sin(t)) * (0.55 + 0.45 * sin(t * 3.7))
            return Float(burst * burst)
        }

        switch state {
        case .connected, .settingsExpanded, .settingsWithHelpTray, .deviceShelf, .shelfTriggers:
            break
        case .disconnected:
            model.isConnected = false
            model.previewSamples = nil
        case .busy:
            model.gate.assumeBusy(.refreshing)
        case .error:
            model.errorMessage = "The device did not answer. Check the cable and try again."
            model.arrangementProblem = "The arrangement could not be applied. Leave full screen and try again."
        case .meterLive:
            model.showMeter = true
            model.isMetering = true
        case .stageConnected:
            model.showStage = true
        case .stageGhost:
            model.showStage = true
            model.isConnected = false
        case .moduleTrayOpen:
            model.expandedModule = state.expandedModule
        case .iconPickerCustom:
            model.menuBarSymbol = .name("sparkles")
        case .hotkeysEnabled:
            model.hotkeys.setEnabled(true)
        case .hotkeysNeedAccess:
            model.hotkeyMonitor.isTrusted = false
            model.hotkeys.setEnabled(true)
        case .flowStepOne:
            model.flowStep = .first
            model.flowLevel = 100
        case .flowStepTwo:
            model.flowMaximum = 100
            model.flowStep = .second
            model.flowLevel = 0
        case .flowStepProblem:
            model.flowMaximum = 100
            model.flowStep = .second
            model.flowLevel = 100
            model.flowProblem = "The level needs to be lower than it was for the maximum."
        case .flowBusy:
            model.flowMaximum = 100
            model.flowStep = .second
            model.flowLevel = 20
            model.flowBusy = true
        case .flowDone:
            model.flowStep = .done
        case .singleStepFlow:
            model.flowIsSingleStep = true
            model.flowStep = .first
        case .errorCard, .errorCardDetails:
            model.problem = GalleryProblem(
                title: "Couldn’t save the level",
                message: "The device didn’t answer. Check its cable and try again.",
                details: "Request failed with HTTP 500:\n{\"error\":\"no answer\",\"attempts\":3}")
        case .checklist:
            model.showsChecklist = true
        }
        return model
    }
}
