import Foundation
import Testing

@testable import BarKitDevices

@Suite("Device motion")
struct DeviceMotionTests {
    @Test("A ghost never moves, so nothing needs drawing")
    func ghost() {
        let motion = DeviceMotion(isConnected: false, at: 10)
        for time in [10, 10.5, 60] {
            #expect(!motion.isMoving(at: time))
            #expect(motion.pose(at: time) == DevicePose())
        }
    }

    @Test("Connecting turns the ghost solid, lifts it and spins it")
    func connecting() {
        var motion = DeviceMotion(isConnected: false)
        motion.setConnected(true, at: 1)
        #expect(motion.pose(at: 1).solid == 0)
        let settled = motion.pose(at: 5)
        #expect(settled.solid == 1)
        #expect(settled.spark < 0.001)
        #expect(abs(settled.rise - 1) < 0.001)
        #expect(settled.turn > 2 * .pi)
        #expect(motion.isMoving(at: 500))
    }

    @Test("It keeps turning, slowest when its front is showing")
    func lingering() {
        let motion = DeviceMotion(isConnected: true)
        var speeds: [(offFront: Double, speed: Double)] = []
        for time in stride(from: 20.0, to: 46, by: 0.05) {
            let turn = motion.pose(at: time).turn
            let speed = (motion.pose(at: time + 0.05).turn - turn) / 0.05
            #expect(speed > 0)
            speeds.append((abs(remainder(turn, 2 * .pi)), speed))
        }
        let front = speeds.filter { $0.offFront < 0.2 }.map(\.speed).max() ?? 1
        let back = speeds.filter { $0.offFront > 2.9 }.map(\.speed).min() ?? 0
        #expect(front < back)
    }

    @Test("A device found connected is already solid and up")
    func foundConnected() {
        let pose = DeviceMotion(isConnected: true, at: 40).pose(at: 40)
        #expect(pose.solid == 1)
        #expect(abs(pose.rise - 1) < 0.01)
    }

    @Test("A device that connected out of sight still makes its entrance")
    func entrance() {
        let motion = DeviceMotion(isConnected: true, arrives: true, at: 40)
        #expect(motion.pose(at: 40).solid == 0)
        #expect(motion.pose(at: 42).solid == 1)
    }

    @Test("Unplugging ends exactly on the ghost, and then stops")
    func disconnecting() {
        for unplugged in [0.05, 0.4, 1.1, 6, 31.7] {
            var motion = DeviceMotion(isConnected: false)
            motion.setConnected(true, at: 0)
            motion.setConnected(false, at: unplugged)
            #expect(motion.isMoving(at: unplugged + 0.5))
            let end = unplugged + DeviceMotion.returning
            #expect(!motion.isMoving(at: end + 0.001))
            #expect(motion.pose(at: end + 0.001) == DevicePose())
        }
    }

    @Test("Plugging in and out at any moment never makes it jump")
    func continuity() {
        let step = 1.0 / 240
        for changes in [[0.3], [0.3, 0.5], [0.3, 0.9, 1.0, 1.6], [0.3, 4.0, 4.7, 5.5], [0.3, 12.0]] {
            var motion = DeviceMotion(isConnected: false)
            var remaining = changes
            var last = motion.pose(at: 0)
            for time in stride(from: step, to: 16, by: step) {
                if let next = remaining.first, next <= time {
                    motion.setConnected(!motion.isConnected, at: next)
                    remaining.removeFirst()
                }
                let pose = motion.pose(at: time)
                #expect(abs(pose.rise - last.rise) < 0.05, "rise at \(time) of \(changes)")
                #expect(abs(pose.solid - last.solid) < 0.05, "solid at \(time) of \(changes)")
                #expect(abs(pose.float - last.float) < 0.1, "float at \(time) of \(changes)")
                #expect(abs(pose.kick - last.kick) < 1, "kick at \(time) of \(changes)")
                #expect(abs(remainder(pose.turn - last.turn, 2 * .pi)) < 0.12, "turn at \(time) of \(changes)")
                last = pose
            }
        }
    }

    @Test("With Reduce Motion it only fades")
    func reducedMotion() {
        var motion = DeviceMotion(isConnected: false, reducesMotion: true)
        let ghost = motion.pose(at: 0)
        #expect(!motion.isMoving(at: 0.001 + DeviceMotion.fading) || ghost.solid == 0)
        motion.setConnected(true, at: 1)
        for time in stride(from: 1.0, to: 3, by: 0.05) {
            var pose = motion.pose(at: time)
            #expect(pose.fadesEvenly)
            pose.solid = ghost.solid
            #expect(pose == ghost)
        }
        #expect(motion.pose(at: 1.5).solid == 1)
        #expect(!motion.isMoving(at: 1.5))
    }
}
