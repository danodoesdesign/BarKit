import BarKit
import BarKitTestSupport
import Foundation
import Testing

@Suite("App identity")
struct AppIdentityTests {
    @Test("The log subsystem and support folder default to the bundle identifier and name")
    func defaults() {
        let identity = AppIdentity(name: "Example", bundleIdentifier: "com.example.app")
        #expect(identity.logSubsystem == "com.example.app")
        #expect(identity.supportDirectoryName == "Example")
        #expect(identity.repositoryURL == nil)
        #expect(identity.supportDirectoryURL.lastPathComponent == "Example")
        #expect(identity.supportDirectoryURL.deletingLastPathComponent().lastPathComponent == "Application Support")
    }

    @Test("An issue link carries the template, title, and fields in a stable order")
    func issueURL() throws {
        let url = try #require(
            AppIdentity.test.issueURL(
                template: "device-report.yml",
                title: "Device report: Model X",
                fields: ["shown-as": "Model X", "mac": "Mac16,1"]
            )
        )
        #expect(url.absoluteString.hasPrefix("https://github.com/example/test-app/issues/new?"))
        let items = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        #expect(
            items.map(\.name) == ["template", "title", "mac", "shown-as"]
        )
        #expect(items.first { $0.name == "title" }?.value == "Device report: Model X")
        #expect(items.first { $0.name == "shown-as" }?.value == "Model X")
    }

    @Test("Without a repository there is no issue link")
    func noRepository() {
        let identity = AppIdentity(name: "Example", bundleIdentifier: "com.example.app")
        #expect(identity.issueURL(template: "bug.yml", title: "Bug") == nil)
    }

    @Test("The preview identity keeps the name and moves the bundle identifier aside")
    func previewIdentity() {
        let preview = AppIdentity.test.previewIdentity
        #expect(preview.name == AppIdentity.test.name)
        #expect(preview.bundleIdentifier == "com.example.barkit.tests.preview")
        #expect(preview.logSubsystem == "com.example.barkit.tests.preview")

        let custom = AppIdentity(name: "Example", bundleIdentifier: "com.example.app", logSubsystem: "com.example.logs")
        #expect(custom.previewIdentity.logSubsystem == "com.example.logs", "an explicit subsystem is kept")
    }
}
