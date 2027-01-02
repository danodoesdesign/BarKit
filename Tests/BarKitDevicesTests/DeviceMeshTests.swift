import CoreGraphics
import Testing
import simd

@testable import BarKitDevices

@Suite("Device shapes")
struct DeviceMeshTests {
    /// Round, softened and straight-edged shapes around the origin, for which
    /// outwards is simply away from the middle.
    static let bulging: [(name: String, mesh: DeviceMesh)] = [
        ("slab", .slab(.rectangle(width: 40, height: 20, radius: 4), depth: 10, edge: 2)),
        ("sharp slab", .slab(.rectangle(width: 40, height: 20), depth: 10)),
        ("round slab", .slab(.circle(radius: 12), depth: 6, edge: 1)),
        ("ball", .revolved(DeviceOutline(steps: 24) { t in SIMD2(sin(t * .pi), cos(t * .pi)) * 15 })),
        ("cable", .tube(radius: 2, steps: 6) { t in SIMD3(0, 0, t - 0.5) }),
    ]

    @Test("Normals are unit length and face outwards", arguments: bulging.indices)
    func normals(index: Int) {
        let (name, mesh) = Self.bulging[index]
        #expect(!mesh.triangles.isEmpty, "\(name)")
        #expect(mesh.normals.count == mesh.positions.count)
        for (position, normal) in zip(mesh.positions, mesh.normals) {
            #expect(abs(simd_length(normal) - 1) < 0.001, "\(name) at \(position)")
            #expect(simd_dot(position, normal) > -0.001, "\(name) faces inwards at \(position)")
        }
    }

    @Test("Triangles point at corners that exist", arguments: bulging.indices)
    func indices(index: Int) {
        let mesh = Self.bulging[index].mesh
        #expect(mesh.triangles.count.isMultiple(of: 3))
        #expect(mesh.triangles.allSatisfy { Int($0) < mesh.positions.count })
    }

    @Test("A slab is as big as it is asked to be, softened or not")
    func slabSize() throws {
        for edge in [0, 1, 3.0] {
            let bounds = try #require(
                DeviceMesh.slab(.rectangle(width: 30, height: 50, radius: 5), depth: 8, edge: edge).bounds)
            #expect(simd_distance(bounds.upper - bounds.lower, SIMD3(30, 50, 8)) < 0.01)
        }
    }

    @Test("An open slab is missing only its front")
    func openSlab() {
        let outline = DeviceOutline.rectangle(width: 30, height: 50)
        #expect(abs(flatArea(.slab(outline, depth: 8), at: 4) - 1500) < 0.1)
        #expect(flatArea(.slab(outline, depth: 8, isOpen: true), at: 4) == 0)
        #expect(abs(flatArea(.slab(outline, depth: 8, isOpen: true), at: -4) - 1500) < 0.1)
    }

    @Test("Dividing an outline adds corners along it without moving it")
    func dividing() {
        let outline = DeviceOutline.rectangle(width: 60, height: 20, radius: 3)
        let divided = outline.divided(into: 40)
        let gaps = zip(divided.samples, divided.samples.dropFirst()).map { simd_distance($0.point, $1.point) }
        #expect((gaps.max() ?? 9) <= 160.0 / 40)
        #expect(divided.samples.allSatisfy { abs(simd_length($0.normal) - 1) < 0.001 })
        for sample in outline.samples {
            #expect(divided.samples.contains { simd_distance($0.point, sample.point) < 0.0001 })
        }
        #expect(divided.samples.allSatisfy { abs($0.point.x) <= 30.0001 && abs($0.point.y) <= 10.0001 })
    }

    @Test("Joining keeps both shapes, and moving one leaves the other")
    func joining() throws {
        let disc = DeviceMesh.slab(.circle(radius: 5), depth: 2)
        let pair = disc + disc.moved(20, 0, 0)
        #expect(pair.triangles.count == disc.triangles.count * 2)
        let bounds = try #require(pair.bounds)
        #expect(abs(bounds.lower.x + 5) < 0.01)
        #expect(abs(bounds.upper.x - 25) < 0.01)
    }

    @Test("Turning and mirroring carry the normals along")
    func turning() {
        let face = DeviceMesh.surface(1, by: 1) { u, v in SIMD3(u, v, 0) }
        #expect(face.normals.allSatisfy { simd_distance($0, SIMD3(0, 0, 1)) < 0.001 })
        let up = face.turned(-90, about: SIMD3(1, 0, 0))
        #expect(up.normals.allSatisfy { simd_distance($0, SIMD3(0, 1, 0)) < 0.001 })
        let down = up.mirrored(across: SIMD3(0, 1, 0))
        #expect(down.normals.allSatisfy { simd_distance($0, SIMD3(0, -1, 0)) < 0.001 })
    }

    @Test("A perforated plate covers everything but its holes")
    func perforation() {
        let holes = DeviceHole.grid(columns: 4, rows: 3, pitch: SIMD2(5, 4), radius: 1.2)
        #expect(holes.count == 12)
        let plate = DeviceMesh.perforated(holes, sides: 32, depth: 2)
        let area = flatArea(plate, at: 0)
        #expect(abs(area - (4 * 5 * 3 * 4 - 12 * .pi * 1.2 * 1.2)) < 1)
        let floors = flatArea(plate, at: -2)
        #expect(abs(floors - 12 * .pi * 1.2 * 1.2) < 1)
    }

    @Test("Rings of holes fill a disc without gaps")
    func rings() {
        let holes = DeviceHole.rings([(0, 1), (4, 6), (8, 12)], edge: 10, radius: 1)
        #expect(holes.count == 19)
        let plate = DeviceMesh.perforated(holes, sides: 24, depth: 1)
        #expect(abs(flatArea(plate, at: 0) - (.pi * 100 - 19 * .pi)) < 6)
    }

    @Test("Raised shapes fill between their lines and leave their holes open")
    func raising() {
        let frame = CGMutablePath()
        frame.addRect(CGRect(x: 0, y: 0, width: 10, height: 6))
        frame.addRect(CGRect(x: 2, y: 2, width: 6, height: 2))
        #expect(abs(flatArea(.raised(frame, height: 1), at: 1) - 48) < 0.01)
    }

    @Test("Text is as tall as its capitals are asked to be")
    func text() throws {
        let bounds = try #require(DeviceMesh.text("H", capHeight: 3).bounds)
        #expect(abs(bounds.upper.y - bounds.lower.y - 3) < 0.05)
    }

    /// The area of the triangles that lie flat at a height.
    private func flatArea(_ mesh: DeviceMesh, at height: Float) -> Double {
        stride(from: 0, to: mesh.triangles.count, by: 3).reduce(0) { sum, start in
            let corners = (0..<3).map { mesh.positions[Int(mesh.triangles[start + $0])] }
            guard corners.allSatisfy({ abs($0.z - height) < 0.001 }) else { return sum }
            return sum + Double(simd_length(simd_cross(corners[1] - corners[0], corners[2] - corners[0]))) / 2
        }
    }
}
