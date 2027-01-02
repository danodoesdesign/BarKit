import BarKitDevices
import CoreGraphics
import simd

extension DeviceModel {
    /// The example's made-up device: a volume dial on a cable. It uses one of
    /// each kind of shape, as a model for describing a real one.
    static let deskDial = DeviceModel(
        id: "desk-dial", name: "Desk dial", reach: -70...42,
        stance: DeviceStance(
            width: 190, height: 118,
            resting: DevicePlacement(pitch: -24, yaw: 16, roll: 12, y: 6, lift: 16),
            hovering: DevicePlacement(pitch: -14, yaw: -12, roll: 20, y: 8, scale: 1.06, lift: 48))
    ) {
        typealias Corner = DeviceOutline.Corner
        let body = DeviceMesh.slab(.rectangle(width: 60, height: 78, radius: 11), depth: 18, edge: 3)
        // Outlines spin around y, so a dial on the front is tipped towards z.
        let dial = DeviceMesh.revolved(
            DeviceOutline(corners: [
                Corner(0, 13), Corner(19, 13, radius: 2.5), Corner(21, 0), Corner(21, -1),
            ])
        ).turned(90, about: SIMD3(1, 0, 0)).moved(0, 9, 9)
        let pointer = DeviceMesh.raised(CGPath(rect: CGRect(x: -0.9, y: 8, width: 1.8, height: 8), transform: nil))
            .turned(-35, about: SIMD3(0, 0, 1)).moved(0, 9, 22)
        // The holes need somewhere to go, so their frame has no front of its own.
        let frame = DeviceMesh.slab(
            .rectangle(width: 38.4, height: 11.2, radius: 0.8), depth: 4, edge: 0.5, isOpen: true)
        let holes = DeviceHole.grid(columns: 11, rows: 3, pitch: SIMD2(3.4, 3.4), radius: 1.05)
        let grille = (frame + DeviceMesh.perforated(holes, depth: 1.6).moved(0, 0, 2)).moved(0, -21, 9)
        let label = DeviceMesh.text("BarKit", capHeight: 3.2).moved(-22, -34, 9)
        let lamp = DeviceMesh.revolved(
            DeviceOutline(corners: [Corner(0, 1), Corner(1.8, 1, radius: 0.8), Corner(1.8, 0)])
        )
        .turned(90, about: SIMD3(1, 0, 0)).moved(20, -32.4, 9)
        let cable = DeviceMesh.tube(radius: 1.8, steps: 40) { t in SIMD3(7 * sin(t * 4), -38 - 60 * t, 0) }
        let relief = DeviceMesh.revolved(
            DeviceOutline(corners: [Corner(3.4, 0), Corner(2.6, -9, radius: 0.6), Corner(1.8, -9)])
        ).moved(0, -38, 0)
        return [
            DevicePart(body, .satin(0.86, 0.86, 0.84)),
            DevicePart(grille, .satin(0.3, 0.3, 0.31)),
            DevicePart(dial, .gloss(0.95, 0.36, 0.12)),
            DevicePart(pointer, .matte(1, 1, 1)),
            DevicePart(label, .matte(0.2, 0.2, 0.2)),
            DevicePart(lamp, .lamp(0.25, 0.9, 0.45)),
            DevicePart(cable + relief, .satin(0.2, 0.2, 0.21)),
        ]
    }
}
