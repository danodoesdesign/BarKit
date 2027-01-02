import AppKit
import Metal
import Testing

@testable import BarKitDevices

/// Drives the live view by hand in a window that is never shown, and reads
/// what it would have put on screen. Needs a GPU, but no display.
@MainActor
@Suite("The live stage", .enabled(if: DeviceRenderer.shared != nil))
struct DeviceViewTests {
    private let size = CGSize(width: 120, height: 80)

    /// A view of a puck of its own, since an entrance is only made once.
    private func view(
        connected: Bool, id: String
    ) async throws -> (view: DeviceView, window: NSWindow, model: DeviceModel) {
        let model = DeviceModel(
            id: id, name: "Puck", reach: DeviceModel.testPuck.reach, stance: DeviceModel.testPuck.stance,
            button: DeviceButton(push: SIMD3(5, 0, 0)), parts: DeviceModel.testPuck.parts)
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = DeviceView(model, isConnected: connected, reducesMotion: false)
        window.contentView = view
        view.framebufferOnly = false
        view.loadShape()
        for _ in 0..<500 where view.device == nil { try await Task.sleep(for: .milliseconds(10)) }
        try #require(view.device != nil, "its shape was never built")
        return (view, window, model)
    }

    /// Lets the view draw one frame and copies the picture it presents.
    private func picture(_ view: DeviceView, at time: TimeInterval) throws -> (pixels: [UInt8], hasMore: Bool) {
        let texture = try #require(view.currentDrawable).texture
        let hasMore = view.advance(to: time)
        let row = texture.width * 4
        let renderer = try #require(DeviceRenderer.shared)
        let copy = try #require(renderer.gpu.makeBuffer(length: row * texture.height, options: .storageModeShared))
        let commands = try #require(renderer.queue.makeCommandBuffer())
        let blit = try #require(commands.makeBlitCommandEncoder())
        blit.copy(
            from: texture, sourceSlice: 0, sourceLevel: 0, sourceOrigin: MTLOrigin(),
            sourceSize: MTLSize(width: texture.width, height: texture.height, depth: 1), to: copy,
            destinationOffset: 0, destinationBytesPerRow: row, destinationBytesPerImage: row * texture.height)
        blit.endEncoding()
        commands.commit()
        commands.waitUntilCompleted()
        return (Array(UnsafeRawBufferPointer(start: copy.contents(), count: copy.length)), hasMore)
    }

    private func still(_ model: DeviceModel, _ pose: DevicePose, scale: CGFloat) throws -> [UInt8] {
        let image = try #require(
            DeviceRenderer.shared?.image(of: model, pose: pose, size: size, scale: scale, isDark: false))
        return Array(try #require(image.dataProvider?.data as Data?))
    }

    /// The largest difference anywhere between two pictures, 0...255.
    private func difference(_ one: [UInt8], _ other: [UInt8]) throws -> Int {
        try #require(one.count == other.count)
        return zip(one, other).reduce(0) { max($0, abs(Int($1.0) - Int($1.1))) }
    }

    @Test("A ghost is drawn once, just like its still, and then left alone")
    func ghost() async throws {
        let (view, window, model) = try await view(connected: false, id: "test-live-ghost")
        view.show(model, isConnected: false, reducesMotion: false, isDark: false)
        let (pixels, hasMore) = try picture(view, at: 10)
        #expect(!hasMore)
        let expected = try still(model, DeviceMotion(isConnected: false).pose(at: 0), scale: window.backingScaleFactor)
        #expect(try difference(pixels, expected) <= 2)
        #expect(pixels.contains { $0 > 0 })
    }

    @Test("Plugged in, it plays its entrance and keeps turning")
    func arrives() async throws {
        let (view, window, model) = try await view(connected: false, id: "test-live-arrives")
        view.show(model, isConnected: false, reducesMotion: false, isDark: false)
        let ghost = try picture(view, at: 10).pixels
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)

        let motion = DeviceMotion(isConnected: true, arrives: true)
        for frame in 0...150 {
            let elapsed = Double(frame) / 60
            let (pixels, hasMore) = try picture(view, at: 20 + elapsed)
            #expect(hasMore)
            guard frame.isMultiple(of: 30) else { continue }
            let expected = try still(model, motion.pose(at: elapsed), scale: window.backingScaleFactor)
            #expect(try difference(pixels, expected) <= 6, "frame \(frame)")
            if frame > 0 { #expect(try difference(pixels, ghost) > 60, "frame \(frame) still looks like the ghost") }
        }
    }

    @Test("Time does not pass for it while the menu is closed")
    func closed() async throws {
        let (view, window, model) = try await view(connected: true, id: "test-live-closed")
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)
        for frame in 0...10 { _ = try picture(view, at: 10 + Double(frame) / 60) }
        // Taking it out of the window and putting it back is a menu closing
        // and opening again a minute later.
        window.contentView = nil
        window.contentView = view
        let pixels = try picture(view, at: 70).pixels
        let motion = DeviceMotion(isConnected: true, arrives: true)
        let expected = try still(model, motion.pose(at: 10.0 / 60), scale: window.backingScaleFactor)
        #expect(try difference(pixels, expected) <= 6)
    }

    @Test("Unplugged behind a closed menu, it is simply the ghost again")
    func unplugged() async throws {
        let (view, _, model) = try await view(connected: false, id: "test-live-unplugged")
        view.show(model, isConnected: false, reducesMotion: false, isDark: false)
        let ghost = try picture(view, at: 10).pixels
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)
        for frame in 0...60 { _ = try picture(view, at: 20 + Double(frame) / 60) }
        view.show(model, isConnected: false, reducesMotion: false, isDark: false)
        let (pixels, hasMore) = try picture(view, at: 30)
        #expect(!hasMore)
        #expect(try difference(pixels, ghost) == 0)
    }

    @Test("A press moves it on screen, and one behind a closed menu is not kept for later", arguments: [true, false])
    func pressed(isSeen: Bool) async throws {
        let (view, window, model) = try await view(connected: true, id: "test-live-pressed-\(isSeen)")
        var isOpen = true
        view.isSeen = { isOpen }
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)
        for frame in 0...10 { _ = try picture(view, at: 10 + Double(frame) / 60) }
        isOpen = isSeen
        var press = DevicePress()
        press.tap()
        view.show(model, isConnected: true, press: press, reducesMotion: false, isDark: false)
        for frame in 11...13 { _ = try picture(view, at: 10 + Double(frame) / 60) }
        let pixels = try picture(view, at: 10 + 14.0 / 60).pixels

        var motion = DeviceMotion(isConnected: true, arrives: true)
        if isSeen { motion.press.tap(at: 10.0 / 60) }
        let expected = try still(model, motion.pose(at: 14.0 / 60), scale: window.backingScaleFactor)
        #expect(try difference(pixels, expected) <= 6)
        if isSeen {
            #expect(motion.pose(at: 14.0 / 60).push > 0.9)
        }
    }

    @Test("Asked to rest, it stops drawing once it has arrived, gives way to a press, and then turns on from there")
    func rests() async throws {
        let (view, window, model) = try await view(connected: true, id: "test-live-rests")
        view.isSeen = { true }
        let show = { (press: DevicePress, rests: Bool) in
            view.show(model, isConnected: true, press: press, reducesMotion: false, isDark: false, rests: rests)
        }
        var (press, time) = (DevicePress(), 10.0)
        /// Frames until it stops, or `limit`.
        func frames(limit: Int) throws -> Int {
            for frame in 0..<limit {
                time += 1.0 / 60
                if try !picture(view, at: time).hasMore { return frame }
            }
            return limit
        }
        show(press, true)
        #expect((170...185).contains(try frames(limit: 300)), "it arrives for three seconds")
        let resting = try picture(view, at: time + 60).pixels
        press.tap()
        show(press, true)
        #expect((40...60).contains(try frames(limit: 300)))
        #expect(try difference(try picture(view, at: time + 60).pixels, resting) > 0, "time passed for the press")
        show(press, false)
        #expect(try frames(limit: 100) == 100)
        _ = window
    }

    @Test("Closed, it lets go of the device, and builds it again when it is seen")
    func letsGo() async throws {
        let (view, window, model) = try await view(connected: true, id: "test-live-lets-go")
        var isOpen = true
        view.isSeen = { isOpen }
        view.linger = .milliseconds(200)
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)
        weak let shape = view.shape
        #expect(shape != nil)
        let look = { NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window) }

        // Closed and opened again at once, it is still there.
        isOpen = false
        look()
        isOpen = true
        look()
        try await Task.sleep(for: .milliseconds(400))
        #expect(view.shape != nil && view.shape === shape)

        isOpen = false
        look()
        for _ in 0..<500 where shape != nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(shape == nil, "somebody is holding on to it")

        // Whatever happens to it meanwhile doesn't bring it back.
        var press = DevicePress()
        press.tap()
        view.show(model, isConnected: true, press: press, reducesMotion: false, isDark: false)
        try await Task.sleep(for: .milliseconds(100))
        #expect(view.shape == nil)

        isOpen = true
        look()
        for _ in 0..<500 where view.shape == nil { try await Task.sleep(for: .milliseconds(10)) }
        let pixels = try picture(view, at: 10).pixels
        #expect(pixels.contains { $0 > 0 })
    }

    @Test("Made behind a closed menu, it builds nothing until it is seen")
    func unseen() async throws {
        let window = NSWindow(
            contentRect: CGRect(origin: .zero, size: size), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let view = DeviceView(.testPuck, isConnected: true, reducesMotion: false)
        var isOpen = false
        view.isSeen = { isOpen }
        window.contentView = view
        view.show(.testPuck, isConnected: true, reducesMotion: false, isDark: false)
        try await Task.sleep(for: .milliseconds(200))
        #expect(view.shape == nil)
        isOpen = true
        view.show(.testPuck, isConnected: true, reducesMotion: false, isDark: false)
        for _ in 0..<500 where view.shape == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(view.shape != nil)
    }

    @Test("Covered, it stops asking for frames, and it carries on when it is seen again")
    func covered() async throws {
        let (view, window, model) = try await view(connected: true, id: "test-live-covered")
        var isOpen = true
        view.isSeen = { isOpen }
        view.show(model, isConnected: true, reducesMotion: false, isDark: false)
        let link = try #require(view.link)
        #expect(!link.isPaused)
        isOpen = false
        view.perform(NSSelectorFromString("tick:"), with: link)
        #expect(link.isPaused)
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        #expect(link.isPaused)
        isOpen = true
        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        #expect(!link.isPaused)
    }
}
