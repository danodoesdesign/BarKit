import CoreGraphics
import Testing
import simd

@testable import BarKitDevices

@Suite("Device framing")
struct DeviceSceneTests {
    /// Where a point of the device lands on the stage, -1...1 each way.
    private func place(_ point: SIMD3<Double>, in scene: DeviceScene) -> SIMD2<Double> {
        let clip = scene.toClip * scene.toView * SIMD4<Float>(SIMD4(point, 1))
        return SIMD2(Double(clip.x / clip.w), Double(clip.y / clip.w))
    }

    @Test(
        "All of the stance is in view, whatever the stage's shape",
        arguments: [CGSize(width: 292, height: 168), CGSize(width: 100, height: 168), CGSize(width: 50, height: 50)])
    func fit(size: CGSize) {
        let model = DeviceModel.testPuck
        let scene = DeviceScene(model: model, pose: DevicePose(), size: size, isDark: false)
        let corner = place(SIMD3(model.stance.width / 2, model.stance.height / 2, 0), in: scene)
        #expect(corner.x < 1.001 && corner.y < 1.001)
        #expect(max(corner.x, corner.y) > 0.999)
        // Round things stay round.
        #expect(abs(corner.x / corner.y - model.stance.width / model.stance.height * size.height / size.width) < 0.001)
    }

    @Test("A turn is about the pivot")
    func pivot() {
        var model = DeviceModel.testPuck
        model.pivot = SIMD3(3, -12, 5)
        var pose = DevicePose()
        let still = place(model.pivot, in: DeviceScene(model: model, pose: pose, size: size, isDark: false))
        for turn in [0.7, 2, 4.5] {
            pose.turn = turn
            let turned = place(model.pivot, in: DeviceScene(model: model, pose: pose, size: size, isDark: false))
            #expect(simd_distance(still, turned) < 0.001)
        }
    }

    @Test("Light travels the length of the reach")
    func sweep() {
        var model = DeviceModel.testPuck
        model.pivot = SIMD3(0, 10, 0)
        let scene = DeviceScene(model: model, pose: DevicePose(), size: size, isDark: false)
        #expect(scene.sweep.x == Float(model.reach.upperBound - model.reach.lowerBound))
        #expect(scene.axis.w == Float(10 + model.reach.lowerBound))
    }

    private let size = CGSize(width: 292, height: 168)
}

extension DeviceModel {
    /// A plain disc facing the viewer, 60 across on a 120 by 80 stage.
    static let testPuck = DeviceModel(
        id: "test-puck", name: "Puck", reach: -30...30,
        stance: DeviceStance(width: 120, height: 80, resting: DevicePlacement(), hovering: DevicePlacement(lift: 70))
    ) {
        [DevicePart(.slab(.circle(radius: 30), depth: 9, edge: 2), .gloss(0.9, 0.3, 0.1))]
    }
}
