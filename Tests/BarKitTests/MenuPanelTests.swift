import AppKit
import Observation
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

/// Hosts a view in a window that never shows, so state changes lay out again.
/// Keep the window for as long as the view is measured: a view without one is
/// never told about changes in its geometry.
@MainActor
private func hostInWindow(_ content: some View) -> NSWindow {
    let window = NSWindow(
        contentRect: NSRect(x: -20_000, y: -20_000, width: MenuTheme.Metrics.width, height: 600),
        styleMask: [.borderless], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: content)
    return window
}

/// The height once it has stopped changing, so an animation is never measured
/// part of the way through.
@MainActor
private func settledHeight(of window: NSWindow) async throws -> CGFloat {
    let view = try #require(window.contentView)
    var last: CGFloat = -1
    var repeats = 0
    for _ in 0..<100 where repeats < 5 {
        try await Task.sleep(for: .milliseconds(20))
        view.layoutSubtreeIfNeeded()
        repeats = view.fittingSize.height == last ? repeats + 1 : 0
        last = view.fittingSize.height
    }
    return last
}

@MainActor
@Observable
private final class TakeoverState {
    var showsTakeover = false
    var isExpanded = false
    var fillsHeight = false
    @ObservationIgnored var takeoverHeight: CGFloat?
}

private struct TakeoverHarness: View {
    let state: TakeoverState
    let keepsHeight: Bool

    var body: some View {
        MenuPanel(keepsHeightDuringTakeover: keepsHeight) {
            Text("Header")
        } sections: {
            Text("Section one")
            Text("Section two")
            Text("Section three")
        } footer: {
            Text("Footer")
        } takeover: {
            if state.showsTakeover { TakeoverReader(state: state) }
        }
    }
}

private struct AccordionHarness: View {
    @Bindable var state: TakeoverState

    var body: some View {
        MenuAccordion(isExpanded: $state.isExpanded) { Text("Inside") }
            .frame(width: MenuTheme.Metrics.width)
    }
}

private struct TakeoverReader: View {
    let state: TakeoverState
    @Environment(\.menuTakeoverHeight) private var height

    var body: some View {
        let _ = state.takeoverHeight = height
        Text("Takeover")
            .frame(height: state.fillsHeight ? height : nil)
    }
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

    @Test("A panel that keeps its height gives a short takeover the room it had")
    func takeoverKeepsHeight() async throws {
        let state = TakeoverState()
        let window = hostInWindow(TakeoverHarness(state: state, keepsHeight: true))
        defer { window.close() }
        let menu = try await settledHeight(of: window)
        #expect(state.takeoverHeight == nil)

        state.showsTakeover = true
        #expect(try await settledHeight(of: window) == menu)
        // The header, one gap, and the inset above and below are not the takeover's.
        let chrome = MenuTheme.Metrics.sectionSpacing + MenuTheme.Metrics.verticalInset * 2
        let free = try #require(state.takeoverHeight)
        #expect(free > 0 && free < menu - chrome)

        state.fillsHeight = true
        #expect(try await settledHeight(of: window) == menu, "a takeover that fills the room it was given")

        state.showsTakeover = false
        #expect(try await settledHeight(of: window) == menu)
    }

    @Test("Without it, the takeover sets the height and is told nothing")
    func takeoverSetsHeight() async throws {
        let state = TakeoverState()
        let window = hostInWindow(TakeoverHarness(state: state, keepsHeight: false))
        defer { window.close() }
        let menu = try await settledHeight(of: window)
        state.showsTakeover = true
        #expect(try await settledHeight(of: window) < menu)
        #expect(state.takeoverHeight == nil)
        state.fillsHeight = true
        #expect(try await settledHeight(of: window) < menu, "it keeps its own height")
    }

    @Test("An accordion follows the host's open state")
    func accordionBinding() async throws {
        let state = TakeoverState()
        let window = hostInWindow(AccordionHarness(state: state))
        defer { window.close() }
        let closed = try await settledHeight(of: window)
        state.isExpanded = true
        let open = try await settledHeight(of: window)
        #expect(open > closed)
        state.isExpanded = false
        #expect(try await settledHeight(of: window) == closed)
    }

    @Test("A long error keeps its details to a fixed height")
    func errorDetailsHeight() async throws {
        let short = hostInWindow(MenuErrorDetails("No answer").frame(width: MenuTheme.Metrics.width))
        let long = hostInWindow(
            MenuErrorDetails(String(repeating: "No answer. ", count: 400)).frame(width: MenuTheme.Metrics.width))
        defer {
            short.close()
            long.close()
        }
        #expect(try await settledHeight(of: short) == settledHeight(of: long))
    }

    @Test("Each step of a checklist says where it is without its colour")
    func stepProgress() {
        #expect(MenuStepRow.Progress.allCases.map(\.accessibilityValue) == ["Done", "Next", "Later"])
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
