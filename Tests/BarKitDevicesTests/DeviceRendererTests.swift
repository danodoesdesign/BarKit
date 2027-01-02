import CoreGraphics
import Foundation
import Testing

@testable import BarKitDevices

/// Needs a GPU, so it is skipped on a machine without one.
@Suite("Device drawing", .enabled(if: DeviceRenderer.shared != nil))
struct DeviceRendererTests {
    private let size = CGSize(width: 120, height: 80)

    private func draw(connected: Bool, dark: Bool = false) throws -> Data {
        let pose = DeviceMotion(isConnected: connected).pose(at: 0)
        let renderer = try #require(DeviceRenderer.shared)
        let image = try #require(
            renderer.image(of: .testPuck, pose: pose, size: size, scale: 1, isDark: dark))
        #expect(image.width == 120 && image.height == 80)
        return try #require(image.dataProvider?.data as Data?)
    }

    /// Blue, green, red and opacity at a point, 0...255.
    private func pixel(_ data: Data, _ x: Int, _ y: Int) -> [Int] {
        let start = data.startIndex + (y * 120 + x) * 4
        return data[start..<start + 4].map(Int.init)
    }

    @Test("A connected device is solid and in colour", arguments: [false, true])
    func connected(dark: Bool) throws {
        let middle = pixel(try draw(connected: true, dark: dark), 60, 40)
        #expect(middle[3] == 255)
        #expect(middle[2] > middle[0] + 60, "the orange puck is \(middle)")
    }

    @Test("A ghost lets the page through and has next to no colour", arguments: [false, true])
    func ghost(dark: Bool) throws {
        let middle = pixel(try draw(connected: false, dark: dark), 60, 40)
        #expect((20..<200).contains(middle[3]), "its opacity is \(middle[3])")
        #expect(abs(middle[2] - middle[0]) < 6, "the ghost is \(middle)")
    }

    @Test("The page around it is left clear")
    func surroundings() throws {
        #expect(pixel(try draw(connected: false), 2, 2)[3] == 0)
        #expect(pixel(try draw(connected: true), 2, 2)[3] < 40)
    }

    @Test("The same moment always looks the same")
    func repeatable() throws {
        #expect(try draw(connected: true) == draw(connected: true))
    }

    @Test("A piece standing on another does not blacken what it covers")
    func covered() throws {
        let model = DeviceModel(
            id: "test-stacked", name: "Stacked", reach: -30...30, stance: DeviceModel.testPuck.stance
        ) {
            [
                DevicePart(.slab(.rectangle(width: 60, height: 60), depth: 4), .matte(1, 1, 1)),
                DevicePart(.slab(.circle(radius: 12), depth: 8).moved(0, 0, 5), .matte(1, 1, 1)),
            ]
        }
        let renderer = try #require(DeviceRenderer.shared)
        let shape = try #require(renderer.shape(for: model))
        try #require(shape.tracer != nil)
        let corners = UnsafeBufferPointer(
            start: shape.corners.contents().assumingMemoryBound(to: DeviceShape.Corner.self), count: shape.cornerCount)
        // The top of the lower piece, under the upper one and well clear of it.
        let top = corners.filter { $0.finish == 0 && $0.normal.z > 0.9 }
        let under = top.filter { hypot($0.place.x, $0.place.y) < 11 && hypot($0.place.x, $0.place.y) > 7 }
        #expect(!under.isEmpty)
        #expect(under.allSatisfy { $0.open > 0.4 })
        #expect(top.filter { abs($0.place.x) > 29 }.allSatisfy { $0.open > 0.9 })
        #expect(corners.allSatisfy { (0...1).contains($0.open) })
    }

    @Test("A device with nothing to it draws nothing")
    func empty() throws {
        let nothing = DeviceModel(
            id: "test-nothing", name: "Nothing", reach: 0...1, stance: DeviceModel.testPuck.stance
        ) { [] }
        #expect(DeviceRenderer.shared?.shape(for: nothing) == nil)
    }
}
