import AppKit
import SwiftUI
import Testing

@testable import BarKit

private enum Module: Hashable, Sendable {
    case a
    case b
}

/// Records the module identities a `Group(subviews:)` sees, the way
/// `ControlModulesView` reads them to place the tray anchor.
@MainActor
private final class ModuleProbe {
    var ids: [AnyHashable?] = []
}

private struct ProbeHarness<Content: View>: View {
    let probe: ModuleProbe
    let content: Content

    init(probe: ModuleProbe, @ViewBuilder content: () -> Content) {
        self.probe = probe
        self.content = content()
    }

    var body: some View {
        // The same modifiers ControlModulesView applies before resolving
        // subviews, so the test pins that container values survive them.
        Group(subviews: content.buttonStyle(.plain)) { subviews in
            let _ = record(subviews)
            ForEach(subviews) { subview in
                subview
            }
        }
    }

    @MainActor
    private func record(_ subviews: SubviewsCollection) {
        probe.ids = subviews.map(\.containerValues.controlModuleID)
    }
}

@MainActor
private func host<Content: View>(_ content: Content) -> NSHostingView<Content> {
    let view = NSHostingView(rootView: content)
    view.frame = NSRect(x: 0, y: 0, width: MenuTheme.Metrics.width, height: 600)
    view.layoutSubtreeIfNeeded()
    return view
}

@Suite("Control modules")
@MainActor
struct ControlModuleTests {
    @Test("Modules tag themselves with their identity, through outer modifiers")
    func moduleIdentities() {
        let probe = ModuleProbe()
        _ = host(
            ProbeHarness(probe: probe) {
                ControlModule(Module.a, title: "A", status: "One", systemImage: "a.circle")
                ControlModule(Module.b, title: "B", status: "Two", systemImage: "b.circle") {
                    Text("Menu")
                }
                .disabled(true)
                ToggleControlModule(title: "C", status: "On", systemImage: "c.circle", isOn: .constant(true))
            })
        #expect(probe.ids == [AnyHashable(Module.a), AnyHashable(Module.b), nil])
    }

    @Test("The tray anchors at the centre of the expanded module's slot")
    func trayAnchors() {
        typealias Row = ControlModulesView<Module, EmptyView, EmptyView>
        #expect(Row.trayAnchor(index: 0, count: 3) == UnitPoint(x: 1 / 6, y: 0))
        #expect(Row.trayAnchor(index: 1, count: 3) == UnitPoint(x: 0.5, y: 0))
        #expect(Row.trayAnchor(index: 2, count: 3) == UnitPoint(x: 5 / 6, y: 0))
        #expect(Row.trayAnchor(index: 0, count: 1) == UnitPoint(x: 0.5, y: 0))
        #expect(Row.trayAnchor(index: nil, count: 3) == .top)
    }

    @Test("A row with an open tray is taller than the same row closed")
    func trayGrowsTheRow() {
        let closed = host(
            ControlModulesView(expandedModule: .constant(Module?.none)) {
                ControlModule(Module.a, title: "A", status: "One", systemImage: "a.circle")
                ControlModule(Module.b, title: "B", status: "Two", systemImage: "b.circle")
            } tray: { _ in
                GlassPanel { Text("Tray") }
            })
        let open = host(
            ControlModulesView(expandedModule: .constant(Module.a)) {
                ControlModule(Module.a, title: "A", status: "One", systemImage: "a.circle")
                ControlModule(Module.b, title: "B", status: "Two", systemImage: "b.circle")
            } tray: { _ in
                GlassPanel { Text("Tray") }
            })
        #expect(open.fittingSize.height > closed.fittingSize.height)
    }
}
