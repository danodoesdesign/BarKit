import BarKit
import BarKitTestSupport
import Testing

@Suite("Login item controller")
@MainActor
struct LoginItemControllerTests {
    @Test("The switch reflects the login item after a successful change")
    func reflectsService() {
        let loginItem = FakeLoginItem()
        let controller = LoginItemController(loginItem: loginItem, identity: .test)
        #expect(!controller.isEnabled)

        controller.setEnabled(true)
        #expect(controller.isEnabled && loginItem.isEnabled)
        #expect(controller.lastError == nil)

        controller.setEnabled(false)
        #expect(!controller.isEnabled && !loginItem.isEnabled)
    }

    @Test("A registration that is already on reads as on at launch")
    func readsInitialState() {
        let controller = LoginItemController(loginItem: FakeLoginItem(isEnabled: true), identity: .test)
        #expect(controller.isEnabled)
    }

    @Test("A failed registration leaves the switch off and records the error")
    func failedRegistrationSnapsBack() {
        let controller = LoginItemController(loginItem: FailingLoginItem(), identity: .test)
        controller.setEnabled(true)
        #expect(!controller.isEnabled)
        #expect(controller.lastError != nil)
    }

    @Test("The null login item never turns on")
    func nullLoginItem() {
        let controller = LoginItemController(loginItem: NullLoginItem(), identity: .test)
        controller.setEnabled(true)
        #expect(!controller.isEnabled)
        #expect(controller.lastError == nil)
    }
}
