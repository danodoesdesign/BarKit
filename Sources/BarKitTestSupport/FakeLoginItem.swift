import BarKit

/// A login item that remembers what was written to it, so launch-at-login
/// wiring can be tested without touching `SMAppService`.
@MainActor
public final class FakeLoginItem: LoginItemManaging {
    public private(set) var isEnabled: Bool

    public init(isEnabled: Bool = false) {
        self.isEnabled = isEnabled
    }

    public func setEnabled(_ isEnabled: Bool) throws {
        self.isEnabled = isEnabled
    }
}

/// A login item whose registration always fails, so the snap-back to the
/// real registration state can be tested.
@MainActor
public struct FailingLoginItem: LoginItemManaging {
    public struct Failure: Error {
        public init() {}
    }

    public init() {}

    public var isEnabled: Bool { false }

    public func setEnabled(_ isEnabled: Bool) throws {
        throw Failure()
    }
}
