import CoreGraphics
import Foundation
import Testing
import simd

@testable import BarKitDevices

@Suite("Pressing a device's button")
struct DevicePressTests {
    @Test("A quick press knocks it, swings a little past its place and settles")
    func tap() {
        var press = DevicePressMotion()
        press.tap(at: 1)
        let pushes = stride(from: 1.0, to: 1.9, by: 0.005).map { press.push(at: $0) }
        #expect(abs((pushes.max() ?? 0) - 1) < 0.02)
        let least = pushes.min() ?? 0
        #expect(least < -0.1 && least > -0.25)
        #expect((pushes.firstIndex(of: pushes.max()!) ?? 0) < 15, "it gives way at once")
        #expect(press.isMoving(at: 1.5))
        #expect(!press.isMoving(at: 1.001 + DevicePressMotion.duration))
        #expect(press.push(at: 5) == 0)
    }

    @Test("The button goes all the way in, however short the press, and comes out")
    func button() {
        var press = DevicePressMotion()
        #expect(press.depth(at: 0) == 0)
        press.tap(at: 1)
        #expect(press.depth(at: 1.06) == 1)
        #expect(press.depth(at: 1.3) == 0)
        press.hold(at: 2)
        #expect(press.depth(at: 60) == 1)
        press.letGo(at: 60)
        #expect(press.depth(at: 61) == 0)
    }

    @Test("Held, it stays slightly pushed in, then springs back")
    func hold() {
        var press = DevicePressMotion()
        press.hold(at: 1)
        #expect((1.02...1.2).contains(where: { press.push(at: $0) > DevicePressMotion.held * 1.2 }))
        #expect(press.push(at: 30) == DevicePressMotion.held)
        press.letGo(at: 30)
        #expect(press.push(at: 30) == DevicePressMotion.held)
        #expect(press.push(at: 30.11) < -0.1)
        #expect(press.push(at: 32) == 0)
    }

    @Test("Pressing at any moment never makes it jump")
    func continuity() {
        var press = DevicePressMotion()
        var last = (push: 0.0, depth: 0.0)
        let step = 1.0 / 500
        for frame in 0..<4000 {
            let time = Double(frame) * step
            switch frame {
            case 50, 90, 700: press.tap(at: time)
            case 200, 1200, 1230: press.hold(at: time)
            case 260, 1215, 1900: press.letGo(at: time)
            default: break
            }
            let now = (push: press.push(at: time), depth: press.depth(at: time))
            #expect(abs(now.push - last.push) < 0.12, "push at \(time)")
            #expect(abs(now.depth - last.depth) < 0.06, "depth at \(time)")
            last = now
        }
    }

    @Test("Unplugging lets go, and it still ends exactly on the ghost")
    func unplugged() {
        var motion = DeviceMotion(isConnected: true)
        motion.press.hold(at: 5)
        motion.setConnected(false, at: 6)
        #expect(!motion.press.isHeld)
        #expect(motion.pose(at: 9) == DevicePose())
        #expect(!motion.isMoving(at: 9))
    }

    @Test("It is on top of the turn, which carries on as if nothing had happened")
    func turning() {
        let still = DeviceMotion(isConnected: true)
        var pressed = still
        pressed.press.hold(at: 5)
        var pose = pressed.pose(at: 7)
        #expect(pose.push == DevicePressMotion.held && pose.press == 1)
        (pose.push, pose.press) = (0, 0)
        #expect(pose == still.pose(at: 7))
    }

    @Test("With Reduce Motion nothing moves")
    func reducedMotion() {
        var motion = DeviceMotion(isConnected: true, reducesMotion: true)
        let before = motion.pose(at: 5)
        motion.press.hold(at: 5)
        #expect(motion.pose(at: 5.05) == before)
        #expect(motion.pose(at: 7) == before)
        #expect(!motion.isMoving(at: 5.05))
    }

    @Test("What a stage is told")
    func told() {
        var press = DevicePress()
        press.tap()
        #expect(press.count == 1 && !press.isHeld)
        press.hold()
        press.hold()
        #expect(press.count == 2 && press.isHeld, "still the same press")
        press.letGo()
        #expect(press.count == 2 && !press.isHeld)
    }

    // MARK: On the stage

    /// A plate with a lever down its left side that swings in from the bottom.
    private static let model = DeviceModel(
        id: "test-lever", name: "Lever", reach: -30...30, stance: DeviceModel.testPuck.stance,
        button: DeviceButton(
            push: SIMD3(4, 0, -6), tip: SIMD3(0, 0, -2), swing: -20, hinge: SIMD3(-20, -20, 0), seconds: 0.09)
    ) {
        [
            DevicePart(.slab(.rectangle(width: 40, height: 40), depth: 4), .matte(1, 1, 1)),
            DevicePart(
                .slab(.rectangle(width: 4, height: 40), depth: 4).moved(-30, 0, 0), .gloss(1, 0.1, 0.1),
                isPressed: true),
        ]
    }

    private func scene(push: Double = 0, press: Double = 0, turn: Double = 0) -> DeviceScene {
        var pose = DevicePose()
        (pose.push, pose.press, pose.turn) = (push, press, turn)
        return DeviceScene(model: Self.model, pose: pose, size: CGSize(width: 120, height: 80), isDark: false)
    }

    @Test("It is pushed the way the finger goes, away from the viewer looks smaller")
    func pushed() {
        let (rest, pushed) = (scene(), scene(push: 1))
        #expect(abs(pushed.toView.columns.3.x - rest.toView.columns.3.x - 4) < 0.01)
        #expect(simd_length(pushed.toView.columns.0) < 0.97)
        let behind = scene(push: 1, turn: .pi)
        #expect(behind.toView.columns.3.x < 0, "from behind, the other way")
    }

    @Test("Its button swings about the hinge")
    func swings() {
        let pressed = scene(press: 1).pressed
        let hinge = pressed * SIMD4(-20, -20, 0, 1)
        #expect(simd_distance(hinge, SIMD4(-20, -20, 0, 1)) < 0.001)
        #expect((pressed * SIMD4(-30, 20, 0, 1)).x > -20)
        #expect(simd_distance(scene().pressed * SIMD4(1, 2, 3, 1), SIMD4(1, 2, 3, 1)) < 0.001)
    }

    @Test("Only the button moves in the picture", .enabled(if: DeviceRenderer.shared != nil))
    func drawn() throws {
        func opacity(_ press: Double) throws -> (Int, Int) {
            var pose = DeviceMotion(isConnected: true).pose(at: 0)
            (pose.turn, pose.float, pose.press) = (0, 0, press)
            let image = try #require(
                DeviceRenderer.shared?.image(
                    of: Self.model, pose: pose, size: CGSize(width: 120, height: 80), scale: 1, isDark: false))
            let data = try #require(image.dataProvider?.data as Data?)
            // The top of the lever, and the middle of the plate.
            return (Int(data[(24 * 120 + 30) * 4 + 3]), Int(data[(40 * 120 + 60) * 4 + 3]))
        }
        let (rest, pressed) = (try opacity(0), try opacity(1))
        #expect(rest.0 == 255 && pressed.0 < 200)
        #expect(rest.1 == 255 && pressed.1 == 255)
    }
}

extension ClosedRange<Double> {
    fileprivate func contains(where condition: (Double) -> Bool) -> Bool {
        stride(from: lowerBound, through: upperBound, by: 0.005).contains(where: condition)
    }
}
