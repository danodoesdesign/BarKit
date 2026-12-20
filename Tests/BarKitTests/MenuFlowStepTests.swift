import BarKit
import Testing

@Suite struct MenuFlowStepTests {
    @Test("A single-step flow has no step label")
    func noStepLabelWithoutIndexAndCount() {
        let step = MenuFlowStep(title: "Set the level", instruction: "Adjust, then apply.")
        #expect(step.stepLabel == nil)
    }

    @Test("A step label needs both an index and a count")
    func noStepLabelWithOnlyOne() {
        #expect(MenuFlowStep(title: "First", step: 1, instruction: "Do it.").stepLabel == nil)
        #expect(MenuFlowStep(title: "First", of: 2, instruction: "Do it.").stepLabel == nil)
    }

    @Test("A numbered step reads as index of count")
    func stepLabelWithBoth() {
        let step = MenuFlowStep(title: "Match the maximum", step: 1, of: 2, instruction: "Adjust, then save.")
        #expect(step.stepLabel == "1 of 2")
    }

    @Test("The accessibility label is the title alone for a single step")
    func accessibilityLabelSingleStep() {
        let step = MenuFlowStep(title: "Set the level", instruction: "Adjust, then apply.")
        #expect(step.accessibilityLabel == "Set the level")
    }

    @Test("The accessibility label appends the step for a numbered step")
    func accessibilityLabelNumberedStep() {
        let step = MenuFlowStep(title: "Match the minimum", step: 2, of: 2, instruction: "Adjust, then save.")
        #expect(step.accessibilityLabel == "Match the minimum, step 2 of 2")
    }

    @Test("Steps compare by their words, so a view can animate on change")
    func equality() {
        let first = MenuFlowStep(title: "First", step: 1, of: 2, instruction: "Do it.")
        let same = MenuFlowStep(title: "First", step: 1, of: 2, instruction: "Do it.")
        let refused = MenuFlowStep(title: "First", step: 1, of: 2, instruction: "Do it.", problem: "Not yet.")
        #expect(first == same)
        #expect(first != refused)
    }
}
