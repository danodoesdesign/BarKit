import BarKit
import Testing

@Suite("Brightness presets")
struct BrightnessPresetTests {
    @Test("Presets run from the bottom to the top of the range in order")
    func fractions() {
        let fractions = BrightnessPreset.allCases.map(\.fraction)
        #expect(fractions == [0, 0.25, 0.5, 0.75, 1])
    }

    @Test("Titles and symbols are filled in")
    func labels() {
        let titles = BrightnessPreset.allCases.map(\.title)
        #expect(Set(titles).count == titles.count)
        #expect(BrightnessPreset.allCases.allSatisfy { !$0.systemImage.isEmpty })
    }

    @Test("A preset matches a value within a tenth of a step")
    func matching() {
        #expect(BrightnessPreset.half.matches(fraction: 0.5))
        #expect(BrightnessPreset.half.matches(fraction: 0.52))
        #expect(BrightnessPreset.half.matches(fraction: 0.48))
        #expect(!BrightnessPreset.half.matches(fraction: 0.55))
        #expect(!BrightnessPreset.quarter.matches(fraction: 0.5))
        #expect(BrightnessPreset.highest.matches(fraction: 1))
        #expect(BrightnessPreset.lowest.matches(fraction: 0.01))
    }
}
