import AppKit
import BarKit
import SwiftUI

/// Why a render could not produce a PNG.
public enum PreviewRenderError: Error, Sendable {
    /// The bitmap for a view of this size could not be allocated.
    case bitmapUnavailable(CGSize)
    /// The bitmap could not be encoded as PNG.
    case pngEncodingFailed
    /// The file name would leave the output directory or is empty.
    case invalidName(String)
}

/// Renders a SwiftUI view offscreen inside popover chrome (the same visual
/// effect material and corner radius as a `MenuBarExtra(.window)` menu) and
/// returns or writes the result as a 2× PNG. Built for screenshot tools that
/// run without a window server session in front of the user, such as
/// `RenderGallery`; nothing ever appears on screen.
public enum PreviewRenderer {
    /// The corner radius of the system popover chrome the render imitates.
    private static let chromeCornerRadius: CGFloat = 12
    /// Far enough off every screen that the borderless window never shows.
    private static let offscreenOrigin = NSPoint(x: -20_000, y: -20_000)

    /// Keeps a command-line render tool out of the Dock. Call it once from
    /// the tool's `main.swift` before rendering; it is never called
    /// implicitly, because a library must not change a host app's activation
    /// policy behind its back.
    @MainActor
    public static func prepareForCommandLineUse() {
        NSApplication.shared.setActivationPolicy(.prohibited)
    }

    /// Renders `view` in light or dark appearance and returns the PNG data and
    /// the view's size in points. `settle` gives SwiftUI a run of the main run
    /// loop to lay the view out before it is measured and captured, so a view
    /// that grows after its first layout is not clipped.
    @MainActor
    public static func png(
        of view: some View,
        dark: Bool,
        scale: Int = 2,
        settle: TimeInterval = 0.6
    ) throws -> (data: Data, size: CGSize) {
        guard scale > 0 else { throw PreviewRenderError.bitmapUnavailable(.zero) }

        // The offscreen window is never key, so SwiftUI's own views would draw
        // themselves inactive; this tells them to appear active. AppKit-backed
        // controls (the switch behind `.toggleStyle(.switch)`, for one) decide
        // by the application's activation state instead, which a render tool
        // with a prohibited activation policy never has, so an on switch still
        // renders in its inactive grey: macOS declines cooperative activation
        // for a process that no one interacted with, and forcing it would take
        // deprecated API and steal the user's focus.
        // Nor can the capture see Metal, so views that draw with it are asked
        // for a still instead.
        let host = NSHostingView(rootView: view.environment(\.appearsActive, true).environment(\.stillTime, 0))
        let appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        host.appearance = appearance
        var size = host.fittingSize
        let frame = NSRect(origin: .zero, size: size)

        let effect = NSVisualEffectView(frame: frame)
        effect.material = .popover
        effect.state = .active
        effect.blendingMode = .behindWindow
        effect.wantsLayer = true
        effect.layer?.cornerRadius = chromeCornerRadius
        effect.appearance = appearance
        host.frame = frame
        effect.addSubview(host)

        let window = NSWindow(contentRect: frame, styleMask: [.borderless], backing: .buffered, defer: false)
        // Closing, not just hiding, releases the hosting view and the SwiftUI
        // tree; without this every render would leak a window.
        window.isReleasedWhenClosed = false
        window.appearance = appearance
        window.contentView = effect
        window.setFrameOrigin(offscreenOrigin)
        window.orderBack(nil)
        defer {
            window.contentView = nil
            window.close()
        }

        RunLoop.main.run(until: Date(timeIntervalSinceNow: settle))
        effect.layoutSubtreeIfNeeded()

        // Measure again once SwiftUI has laid the view out in a window; a view
        // that grew after its first pass gets a bigger bitmap, not a crop.
        let settled = host.fittingSize
        if settled != size {
            size = settled
            let settledFrame = NSRect(origin: .zero, size: size)
            host.frame = settledFrame
            effect.frame = settledFrame
            window.setContentSize(size)
            effect.layoutSubtreeIfNeeded()
        }

        let pixelsWide = Int((size.width * CGFloat(scale)).rounded())
        let pixelsHigh = Int((size.height * CGFloat(scale)).rounded())
        guard
            let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil,
                pixelsWide: pixelsWide,
                pixelsHigh: pixelsHigh,
                bitsPerSample: 8,
                samplesPerPixel: 4,
                hasAlpha: true,
                isPlanar: false,
                colorSpaceName: .deviceRGB,
                bytesPerRow: 0,
                bitsPerPixel: 0
            )
        else {
            throw PreviewRenderError.bitmapUnavailable(size)
        }
        rep.size = NSSize(width: CGFloat(pixelsWide) / CGFloat(scale), height: CGFloat(pixelsHigh) / CGFloat(scale))
        effect.cacheDisplay(in: effect.bounds, to: rep)
        guard let png = rep.representation(using: .png, properties: [:]) else {
            throw PreviewRenderError.pngEncodingFailed
        }
        return (png, size)
    }

    /// Renders one view and writes it as `<name>-light.png` or
    /// `<name>-dark.png` in `directory`, creating the directory if needed.
    /// Returns the file written.
    @MainActor
    @discardableResult
    public static func write(
        _ view: some View,
        named name: String,
        dark: Bool,
        to directory: String,
        scale: Int = 2,
        settle: TimeInterval = 0.6
    ) throws -> URL {
        try render(view, named: name, dark: dark, to: directory, scale: scale, settle: settle).url
    }

    /// Renders every state in light and dark, reports each file through
    /// `onWrite` (printing by default), and returns the files written, for a
    /// render tool's `main.swift`:
    ///
    /// ```swift
    /// PreviewRenderer.prepareForCommandLineUse()
    /// try PreviewRenderer.renderAll(GalleryState.self, to: "build/gallery") {
    ///     GalleryMenu(model: .preview($0), state: $0)
    /// }
    /// ```
    @MainActor
    @discardableResult
    public static func renderAll<PreviewState: CaseIterable & RawRepresentable<String>>(
        _ states: PreviewState.Type,
        to directory: String,
        scale: Int = 2,
        settle: TimeInterval = 0.6,
        onWrite: (URL, CGSize) -> Void = { url, size in
            print("wrote \(url.lastPathComponent) \(Int(size.width))x\(Int(size.height))")
        },
        @ViewBuilder view: @MainActor (PreviewState) -> some View
    ) throws -> [URL] {
        var written: [URL] = []
        for state in states.allCases {
            for dark in [true, false] {
                let result = try render(
                    view(state), named: state.rawValue, dark: dark, to: directory, scale: scale, settle: settle)
                onWrite(result.url, result.size)
                written.append(result.url)
            }
        }
        return written
    }

    @MainActor
    private static func render(
        _ view: some View,
        named name: String,
        dark: Bool,
        to directory: String,
        scale: Int,
        settle: TimeInterval
    ) throws -> (url: URL, size: CGSize) {
        guard !name.isEmpty, !name.contains("/"), name != "..", name != "." else {
            throw PreviewRenderError.invalidName(name)
        }
        try FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        let rendered = try png(of: view, dark: dark, scale: scale, settle: settle)
        let url = URL(fileURLWithPath: directory).appending(path: "\(name)-\(dark ? "dark" : "light").png")
        try rendered.data.write(to: url)
        return (url, rendered.size)
    }

}
