import BarKit

/// An arrival trigger fired by hand, with a record of how it was started and
/// stopped and a settable answer to "is a retry worth it".
@MainActor
public final class FakeArrivalTrigger: ArrivalTrigger {
    public var shouldRetry = true
    public private(set) var startCount = 0
    public private(set) var stopCount = 0
    private var handler: (@MainActor () -> Void)?

    public init(shouldRetry: Bool = true) {
        self.shouldRetry = shouldRetry
    }

    /// Whether `start` has been called without a matching `stop`.
    public var isStarted: Bool {
        handler != nil
    }

    public func start(_ fire: @escaping @MainActor () -> Void) {
        startCount += 1
        handler = fire
    }

    public func stop() {
        stopCount += 1
        handler = nil
    }

    /// Simulates the system event. Does nothing before `start` or after `stop`.
    public func fire() {
        handler?()
    }
}
