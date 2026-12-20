import BarKit
import BarKitTestSupport
import Testing

@MainActor
struct MenuBarStatusControllerTests {
    private let symbols = MenuBarStatusSymbols(
        idle: .name("circle"),
        working: .name("ellipsis.circle"),
        success: .name("checkmark.circle.fill"),
        failure: .name("exclamationmark.triangle.fill")
    )

    @Test("moves from idle through working and a transient success")
    func successLifecycle() async {
        let controller = MenuBarStatusController(symbols: symbols, clock: ImmediateClock())

        #expect(controller.phase == .idle)
        #expect(controller.symbol == .name("circle"))
        let operation = controller.begin()
        #expect(controller.phase == .working)
        #expect(controller.symbol == .name("ellipsis.circle"))

        controller.finish(.success, operation: operation)
        #expect(controller.phase == .success)
        #expect(controller.symbol == .name("checkmark.circle.fill"))

        await settleTasks()
        #expect(controller.phase == .idle)
    }

    @Test("shows failure before returning to idle")
    func failureLifecycle() async {
        let controller = MenuBarStatusController(symbols: symbols, clock: ImmediateClock())
        let operation = controller.begin()

        controller.finish(.failure, operation: operation)
        #expect(controller.phase == .failure)
        #expect(controller.symbol == .name("exclamationmark.triangle.fill"))

        await settleTasks()
        #expect(controller.phase == .idle)
    }

    @Test("ignores stale and foreign operation completions")
    func staleAndForeignOperations() {
        let controller = MenuBarStatusController(symbols: symbols)
        let other = MenuBarStatusController(symbols: symbols)
        let stale = controller.begin()
        let current = controller.begin()
        let foreign = other.begin()

        controller.finish(.success, operation: stale)
        controller.finish(.failure, operation: foreign)
        #expect(controller.phase == .working)

        controller.finish(.success, operation: current)
        #expect(controller.phase == .success)
        controller.reset()
    }

    @Test("consumes an operation token on its first completion")
    func duplicateCompletionIsIgnored() async {
        let controller = MenuBarStatusController(symbols: symbols, clock: ImmediateClock())
        let operation = controller.begin()

        controller.finish(.success, operation: operation)
        controller.finish(.failure, operation: operation)
        #expect(controller.phase == .success)

        await settleTasks()
        #expect(controller.phase == .idle)

        controller.finish(.failure, operation: operation)
        #expect(controller.phase == .idle)
    }

    @Test("cancel and reset invalidate pending results")
    func cancellationAndReset() async {
        let controller = MenuBarStatusController(symbols: symbols, clock: ImmediateClock())
        let cancelled = controller.begin()
        controller.cancel(cancelled)
        #expect(controller.phase == .idle)

        let reset = controller.begin()
        controller.reset()
        controller.finish(.failure, operation: reset)
        await settleTasks()
        #expect(controller.phase == .idle)
    }

    private func settleTasks() async {
        for _ in 0..<4 { await Task.yield() }
    }
}
