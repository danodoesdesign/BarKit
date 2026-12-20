import Foundation

extension UserDefaults {
    /// A fresh, empty defaults suite for one test or preview, so nothing reads
    /// or writes the user's real preferences. The suite is named after the
    /// caller plus a UUID and its persistent domain is cleared first.
    public static func isolated(_ name: String = #function) -> UserDefaults {
        let suite = "BarKitTestSupport.\(name).\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }
}
