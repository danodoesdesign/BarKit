import BarKit
import Foundation

extension AppIdentity {
    /// An identity for tests: a bundle identifier no installed app uses, and
    /// a repository so issue links can be checked.
    public static let test = AppIdentity(
        name: "Test App",
        bundleIdentifier: "com.example.barkit.tests",
        repositoryURL: URL(string: "https://github.com/example/test-app")
    )
}
