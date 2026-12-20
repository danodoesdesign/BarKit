import BarKit
import BarKitTestSupport
import Testing

/// The app's side of the watcher: counts refreshes and busy checks and
/// decides when the device counts as connected.
@MainActor
private final class AppProbe {
    var refreshes = 0
    var busyChecks = 0
    /// How many busy checks answer "busy" before the app is free.
    var busyFor = 0
    /// The refresh count at which the device is found.
    var connectsOnRefresh = Int.max

    var isConnected: Bool { refreshes >= connectsOnRefresh }
}

@Suite("Device arrival watcher")
@MainActor
struct DeviceArrivalWatcherTests {
    private func makeWatcher(
        trigger: FakeArrivalTrigger,
        probe: AppProbe,
        ladder: DeviceArrivalWatcher.RetryLadder = .default
    ) -> DeviceArrivalWatcher {
        let watcher = DeviceArrivalWatcher(trigger: trigger, clock: ImmediateClock(), ladder: ladder, identity: .test)
        watcher.refresh = { probe.refreshes += 1 }
        watcher.isConnected = { probe.isConnected }
        watcher.isBusy = {
            probe.busyChecks += 1
            return probe.busyChecks <= probe.busyFor
        }
        return watcher
    }

    @Test("A trigger refreshes up the ladder until the device is connected")
    func retriesUntilConnected() async {
        let trigger = FakeArrivalTrigger()
        let probe = AppProbe()
        probe.connectsOnRefresh = 3
        let watcher = makeWatcher(trigger: trigger, probe: probe)

        watcher.start()
        #expect(trigger.startCount == 1 && trigger.isStarted)
        trigger.fire()
        await watcher.task?.value
        #expect(probe.refreshes == 3, "stops as soon as the device is found")

        watcher.stop()
        #expect(trigger.stopCount == 1 && !trigger.isStarted)
        #expect(watcher.task == nil)
    }

    @Test("Every rung is tried when the device never appears")
    func exhaustsTheLadder() async {
        let trigger = FakeArrivalTrigger()
        let probe = AppProbe()
        let watcher = makeWatcher(trigger: trigger, probe: probe)

        watcher.signal()
        await watcher.task?.value
        #expect(probe.refreshes == DeviceArrivalWatcher.RetryLadder.default.attempts)

        let once = makeWatcher(trigger: trigger, probe: probe, ladder: .once)
        once.signal()
        await once.task?.value
        #expect(probe.refreshes == DeviceArrivalWatcher.RetryLadder.default.attempts + 1)
    }

    @Test("The ladder stops when the trigger says a retry is pointless")
    func stopsWhenTriggerSaysNotToRetry() async {
        let trigger = FakeArrivalTrigger(shouldRetry: false)
        let probe = AppProbe()
        let watcher = makeWatcher(trigger: trigger, probe: probe)

        watcher.signal()
        await watcher.task?.value
        #expect(probe.refreshes == 1)

        trigger.shouldRetry = true
        watcher.signal()
        await watcher.task?.value
        #expect(probe.refreshes == 1 + DeviceArrivalWatcher.RetryLadder.default.attempts)
    }

    @Test("A refresh waits out a busy app rather than interrupting it")
    func waitsOutBusy() async {
        let trigger = FakeArrivalTrigger()
        let probe = AppProbe()
        probe.busyFor = 3
        probe.connectsOnRefresh = 1
        let watcher = makeWatcher(trigger: trigger, probe: probe)

        watcher.signal()
        await watcher.task?.value
        #expect(probe.busyChecks == 4, "three busy answers, then one free")
        #expect(probe.refreshes == 1)
    }

    @Test("A new signal replaces the pending ladder")
    func signalReplacesPendingTask() async {
        let trigger = FakeArrivalTrigger()
        let probe = AppProbe()
        probe.connectsOnRefresh = 1
        let watcher = makeWatcher(trigger: trigger, probe: probe)

        watcher.signal()
        let first = watcher.task
        watcher.signal()
        #expect(first?.isCancelled == true)
        await first?.value
        await watcher.task?.value
        #expect(probe.refreshes == 1)
    }
}
