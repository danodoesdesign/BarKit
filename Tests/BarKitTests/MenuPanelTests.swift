import AppKit
import SwiftUI
import Testing

@testable import BarKit

/// Records what a `Group(subviews:)` sees when SwiftUI resolves a view tree,
/// so tests can check container values and child counts the way `MenuPanel`
/// reads them.
@MainActor
private final class SubviewProbe {
    var insets: [MenuSectionInset] = []
    var count = -1
}

private struct ProbeHarness<Content: View>: View {
    let probe: SubviewProbe
    let content: Content

    init(probe: SubviewProbe, @ViewBuilder content: () -> Content) {
        self.probe = probe
        self.content = content()
    }

    var body: some View {
        Group(subviews: content) { subviews in
            let _ = record(subviews)
            ForEach(subviews) { subview in
                subview
            }
        }
    }

    @MainActor
    private func record(_ subviews: SubviewsCollection) {
        probe.count = subviews.count
        probe.insets = subviews.map(\.containerValues.menuSectionInset)
    }
}

/// Hosts a view offscreen and runs one layout pass, which is enough for
/// SwiftUI to evaluate `Group(subviews:)`.
@MainActor
private func host<Content: View>(_ content: Content) -> NSHostingView<Content> {
    let view = NSHostingView(rootView: content)
    view.frame = NSRect(x: 0, y: 0, width: MenuTheme.Metrics.width, height: 600)
    view.layoutSubtreeIfNeeded()
    return view
}

@Suite("Menu panel layout")
@MainActor
struct MenuPanelTests {
    @Test("Section inset defaults to row and the modifier overrides it")
    func sectionInsetContainerValue() {
        let probe = SubviewProbe()
        _ = host(
            ProbeHarness(probe: probe) {
                Text("Row")
                Text("Content").menuSectionInset(.content)
                Text("Row again").menuSectionInset(.row)
            })
        #expect(probe.insets == [.row, .content, .row])
    }

    @Test("Conditional and repeated children flatten into top-level sections")
    func flattenedChildren() {
        let probe = SubviewProbe()
        let flag = true
        _ = host(
            ProbeHarness(probe: probe) {
                Text("One")
                if flag {
                    Text("Two")
                }
                ForEach(["Three", "Four"], id: \.self) { name in
                    Text(name)
                }
            })
        #expect(probe.count == 4)
    }

    @Test("An empty builder yields no subviews")
    func emptyBuilder() {
        let probe = SubviewProbe()
        let flag = false
        _ = host(
            ProbeHarness(probe: probe) {
                if flag {
                    Text("Never")
                }
            })
        #expect(probe.count == 0)
    }

    @Test("Each inset resolves to its theme metric")
    func insetMetrics() {
        #expect(MenuSectionInset.row.horizontalInset == MenuTheme.Metrics.rowInset)
        #expect(MenuSectionInset.content.horizontalInset == MenuTheme.Metrics.contentInset)
        #expect(MenuSectionInset.row.horizontalInset < MenuSectionInset.content.horizontalInset)
    }

    @Test("The panel lays out at the menu width")
    func panelWidth() {
        let view = host(
            MenuPanel {
                Text("Header")
            } hero: {
                Text("Hero")
            } sections: {
                Text("Section")
            } footer: {
                Text("Footer")
            })
        #expect(view.fittingSize.width == MenuTheme.Metrics.width)
        #expect(view.fittingSize.height > MenuTheme.Metrics.verticalInset * 2)
    }

    @Test("A panel with a takeover is shorter than the same panel without one")
    func takeoverReplacesSections() {
        let sections = host(
            MenuPanel {
                Text("Header")
            } sections: {
                Text("Section one")
                Text("Section two")
                Text("Section three")
            } footer: {
                Text("Footer")
            })
        let takeover = host(
            MenuPanel {
                Text("Header")
            } sections: {
                Text("Section one")
                Text("Section two")
                Text("Section three")
            } footer: {
                Text("Footer")
            } takeover: {
                Text("Takeover")
            })
        #expect(takeover.fittingSize.height < sections.fittingSize.height)
    }

    @Test("A settings stack hosts its groups at the menu width")
    func settingsStack() {
        let view = host(
            SettingsStack {
                Text("Shortcut")
                Text("Icon")
                Text("Toggles")
            }
            .frame(width: MenuTheme.Metrics.width))
        let gaps = MenuTheme.Metrics.settingSpacing * 4
        #expect(view.fittingSize.width == MenuTheme.Metrics.width)
        #expect(view.fittingSize.height > gaps)
    }
}
