import BarKit
import BarKitGallery
import Foundation
import Testing

@Suite("Gallery catalogue")
struct GalleryCatalogueTests {
    /// Public views that live outside `Sources/BarKit`, so the scan below
    /// cannot find them. Add a name here when another module gains a view.
    static let viewsInOtherModules = ["DeviceStage", "HotkeySettingsSection"]

    /// The repository root, found from this file's path.
    static let repositoryRoot = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()  // BarKitGalleryTests
        .deletingLastPathComponent()  // Tests
        .deletingLastPathComponent()

    /// Every `public struct … : View` under `Sources/BarKit`, read from the
    /// sources at test time so a new view cannot ship without a gallery entry.
    static func scannedPublicViews() throws -> [String] {
        let sources = repositoryRoot.appending(path: "Sources/BarKit")
        let files = try #require(FileManager.default.enumerator(at: sources, includingPropertiesForKeys: nil))
        var names: [String] = []
        for case let url as URL in files where url.pathExtension == "swift" {
            let text = try String(contentsOf: url, encoding: .utf8)
            for match in text.matches(of: /public struct (\w+)(?:<[^>]*>)?: View\b/) {
                names.append(String(match.1))
            }
        }
        return names.sorted()
    }

    @Test("Every public view has at least one entry")
    func completeness() throws {
        let scanned = try Self.scannedPublicViews()
        #expect(scanned.count >= 20, "the scan found \(scanned.count) views; is the repository root right?")
        let covered = Set(GalleryCatalogue.entries.map(\.component))
        for view in scanned + Self.viewsInOtherModules {
            #expect(covered.contains(view), "\(view) has no gallery entry")
        }
    }

    @Test("Every entry names a public view")
    func entriesNameRealViews() throws {
        let known = Set(try Self.scannedPublicViews() + Self.viewsInOtherModules)
        for entry in GalleryCatalogue.entries {
            #expect(known.contains(entry.component), "\(entry.id) names \(entry.component), which is not a public view")
        }
    }

    @Test("Entry ids are unique and kebab-case")
    func identifiers() {
        let ids = GalleryCatalogue.entries.map(\.id)
        #expect(Set(ids).count == ids.count, "Duplicate gallery entry ids")
        for id in ids {
            #expect(id.wholeMatch(of: /[a-z0-9]+(-[a-z0-9]+)*/) != nil, "\(id) is not kebab-case")
        }
    }

    @Test("Every state is shown by at least one entry")
    func statesAreUsed() {
        let used = Set(GalleryCatalogue.entries.map(\.state))
        for state in GalleryState.allCases {
            #expect(used.contains(state), "\(state.rawValue) is rendered but catalogued nowhere")
        }
    }

    @Test("State file names are unique and safe")
    func stateNames() {
        let names = GalleryState.allCases.map(\.rawValue)
        #expect(Set(names).count == names.count)
        for name in names {
            #expect(name.wholeMatch(of: /[A-Za-z0-9]+/) != nil, "\(name) would make an awkward file name")
        }
    }
}

@Suite("Gallery model previews")
@MainActor
struct GalleryModelPreviewTests {
    @Test("Flow states put the model at the matching step")
    func flowStates() {
        #expect(GalleryModel.preview(.flowStepOne).flowStep == .first)
        #expect(GalleryModel.preview(.flowStepTwo).flowStep == .second)
        #expect(GalleryModel.preview(.flowStepProblem).flowProblem != nil)
        #expect(GalleryModel.preview(.flowBusy).flowBusy)
        #expect(GalleryModel.preview(.flowDone).flowStep == .done)
        let single = GalleryModel.preview(.singleStepFlow)
        #expect(single.flowStep == .first)
        #expect(single.flowIsSingleStep)
        #expect(GalleryModel.preview(.connected).flowStep == nil)
    }

    @Test("Device states set the header and the modules")
    func deviceStates() {
        let disconnected = GalleryModel.preview(.disconnected)
        #expect(!disconnected.isConnected)
        #expect(!disconnected.presence.isConnected)
        #expect(disconnected.statusText == "Not connected")

        let busy = GalleryModel.preview(.busy)
        #expect(busy.gate.isWorking)
        #expect(busy.gate.activity?.statusText == "Refreshing")

        let error = GalleryModel.preview(.error)
        #expect(error.errorMessage != nil)
        #expect(error.statusText == error.errorMessage)

        #expect(GalleryModel.preview(.meterLive).showMeter)
        #expect(GalleryModel.preview(.stageConnected).showStage)
        #expect(GalleryModel.preview(.stageConnected).isConnected)
        #expect(!GalleryModel.preview(.stageGhost).isConnected)
        #expect(GalleryModel.preview(.moduleTrayOpen).expandedModule == .arrangement)
        #expect(GalleryModel.preview(.iconPickerCustom).menuBarSymbol == .name("sparkles"))
    }

    @Test("The flow refuses a second step that is not below the first")
    func flowRefusal() {
        let model = GalleryModel.preview(.connected)
        model.beginFlow()
        model.flowLevel = 80
        model.advanceFlow()
        #expect(model.flowStep == .second)
        model.flowLevel = 90
        model.advanceFlow()
        #expect(model.flowStep == .second)
        #expect(model.flowProblem != nil)
        model.cancelFlow()
        #expect(model.flowStep == nil)
        #expect(model.flowProblem == nil)
    }

    @Test("The menu bar symbol is validated and stored")
    func menuBarSymbol() {
        let model = GalleryModel.preview(.connected)
        #expect(!model.setMenuBarSymbol(from: "not.a.real.symbol.name"))
        #expect(model.menuBarSymbol == .name("display"))
        #expect(model.setMenuBarSymbol(from: "mug.fill"))
        #expect(model.menuBarSymbol == .name("mug.fill"))
        #expect(model.preferences.string(SharedDefaultsKey.menuBarSymbol) == "mug.fill")
    }
}
