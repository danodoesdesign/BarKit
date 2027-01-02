import AppKit
import SwiftUI
import Testing

@testable import BarKit

@Suite("Adaptive device shelf")
struct DeviceShelfTests {
    @Test("Selection always resolves to an editor that is present")
    func selection() {
        for preferred in [true, false] {
            #expect(!DeviceShelfState.empty.editsSecondary(preferred: preferred))
            #expect(!DeviceShelfState.primary.editsSecondary(preferred: preferred))
            #expect(DeviceShelfState.secondary.editsSecondary(preferred: preferred))
            #expect(DeviceShelfState.both.editsSecondary(preferred: preferred) == preferred)
        }
    }

    @Test("The outside edges stay fixed and the grid reclaims the whole gap")
    func geometry() {
        let left = ShelfLayout(.primary)
        let both = ShelfLayout(.both)
        let right = ShelfLayout(.secondary)
        #expect(left.column(secondary: false, in: 292).width == 292)
        #expect(right.column(secondary: true, in: 292).width == 292)
        let first = both.column(secondary: false, in: 292)
        let last = both.column(secondary: true, in: 292)
        #expect(first.width == 142 && first.minX == 0)
        #expect(last.minX - first.maxX == 8 && last.maxX == 292)
        var midway = both
        midway.animatableData.second = 0.5
        #expect(midway.column(secondary: false, in: 292).maxX == 217)
        #expect(midway.column(secondary: true, in: 292).minX == 221)
        midway.animatableData = AnimatablePair(0.5, 1)
        #expect(midway.column(secondary: true, in: 292).minX == 75)
    }
}

@MainActor
private final class ShelfSample {
    var leading: [CGRect] = []
    var trailing: [CGRect] = []
}

@MainActor
@Suite("Device shelf in a menu window")
struct DeviceShelfWindowTests {
    @Test("Active boards resize in place and the extra board comes in on the right")
    func resize() {
        let sample = ShelfSample()
        func menu(_ state: DeviceShelfState) -> some View {
            DeviceShelf(state) {
                Color.blue.frame(height: 60)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("shelf")) }
                        action: { sample.leading.append($0) }
            } secondary: {
                Color.orange.frame(height: 60)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("shelf")) }
                        action: { sample.trailing.append($0) }
            }
            .frame(width: 292)
            .coordinateSpace(.named("shelf"))
        }
        let host = NSHostingView(rootView: menu(.primary))
        let window = NSWindow(
            contentRect: CGRect(x: -20000, y: -20000, width: 292, height: 60),
            styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.setFrameOrigin(CGPoint(x: -20000, y: -20000))
        window.orderBack(nil)
        defer { window.close() }
        func settle(_ time: TimeInterval = 0.45) {
            host.layoutSubtreeIfNeeded()
            RunLoop.main.run(until: Date(timeIntervalSinceNow: time))
        }
        settle(0.1)
        #expect(sample.leading.last?.width == 292)
        #expect(sample.trailing.isEmpty)
        host.rootView = menu(.both)
        settle()
        #expect(sample.leading.last?.width == 142)
        #expect(sample.trailing.last?.minX == 150)
        #expect(sample.trailing.last?.width == 142)
        if ProcessInfo.processInfo.environment["BARKIT_CHECK_MOTION"] == "1" {
            let widths = Set(sample.leading.map { Int($0.width.rounded()) })
            let positions = Set(sample.trailing.map { Int($0.minX.rounded()) })
            print("Shelf widths sampled", widths.count, "Secondary positions sampled", positions.count)
            #expect(sample.leading.contains { $0.width > 142 && $0.width < 292 })
            #expect(sample.trailing.contains { $0.minX > 150 && $0.minX < 292 })
        }
        host.rootView = menu(.primary)
        settle()
        #expect(sample.leading.last?.width == 292)
        host.rootView = menu(.both)
        settle(0.1)
        host.rootView = menu(.primary)
        settle()
        #expect(sample.leading.last?.width == 292)
        host.rootView = menu(.both)
        settle()
        host.rootView = menu(.secondary)
        settle()
        #expect(sample.trailing.last?.minX == 0)
        #expect(sample.trailing.last?.width == 292)
        host.rootView = menu(.primary)
        settle()
        #expect(sample.leading.last?.width == 292)
    }

    @Test("The live meter and the canvas share the trailing sample and the leading silence")
    func waveform() {
        let bars = LevelHistoryBars.bars(for: [0, 1], in: CGSize(width: 13, height: 24))
        #expect(bars.count == 3)
        #expect(bars.map(\.isSilent) == [true, true, false])
        #expect(bars.last?.rect == CGRect(x: 10, y: 1, width: 3, height: 22))
    }

    @Test("The menu fits its content up to the available display height")
    func fits() {
        let host = NSHostingView(rootView: MenuViewport(maxHeight: 420) { Color.clear.frame(height: 920) })
        host.layoutSubtreeIfNeeded()
        #expect(host.fittingSize.width == 320)
        #expect(host.fittingSize.height == 420)
    }

    @Test("Overflow preserves the full menu width and remains scrollable")
    @MainActor func viewportWidth() async throws {
        func scrollView(in view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            return view.subviews.lazy.compactMap { scrollView(in: $0) }.first
        }
        let host = NSHostingView(rootView: MenuViewport(maxHeight: 420) { Color.clear.frame(height: 920) })
        let window = NSWindow(contentRect: NSRect(x: -20000, y: -20000, width: 320, height: 420),
                              styleMask: [.borderless], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        defer { window.close() }
        for height in [920, 180, 920] {
            host.rootView = MenuViewport(maxHeight: 420) { Color.clear.frame(height: CGFloat(height)) }
            host.layoutSubtreeIfNeeded()
            try await Task.sleep(for: .milliseconds(80))
            let scroll = try #require(scrollView(in: host))
            scroll.scrollerStyle = .legacy
            scroll.tile()
            try await Task.sleep(for: .milliseconds(60))
            host.layoutSubtreeIfNeeded()
            #expect(scroll.contentSize.width == 320)
            #expect(scroll.contentView.bounds.minX == 0)
            if height > 420 {
                let document = try #require(scroll.documentView)
                #expect(document.frame.height > scroll.contentSize.height)
                scroll.contentView.scroll(to: NSPoint(x: 0, y: 60))
                #expect(scroll.contentView.bounds.minY > 0)
            }
        }
    }
}
