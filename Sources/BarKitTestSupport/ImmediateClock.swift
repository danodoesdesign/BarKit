/// A clock whose sleeps return at once, so scheduled work runs immediately.
/// Cancellation is still honoured, so a cancelled task stops where it would.
public struct ImmediateClock: Clock {
    public typealias Instant = ContinuousClock.Instant

    public init() {}

    public var now: Instant { ContinuousClock().now }
    public var minimumResolution: Duration { .zero }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
    }
}
