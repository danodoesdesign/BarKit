import BarKit
import Testing

@Suite("Level meter")
struct LevelMeterRowTests {
    @Test("Exaggeration keeps the ends fixed")
    func endpoints() {
        #expect(LevelMeterRow.exaggerate(0) == 0)
        #expect(LevelMeterRow.exaggerate(1) == 1)
    }

    @Test("Exaggeration clamps readings outside 0…1")
    func clamps() {
        #expect(LevelMeterRow.exaggerate(-0.5) == 0)
        #expect(LevelMeterRow.exaggerate(2) == 1)
    }

    @Test("Exaggeration never decreases")
    func monotonic() {
        let steps = stride(from: Float(0), through: 1, by: 0.01).map(LevelMeterRow.exaggerate)
        for (lower, upper) in zip(steps, steps.dropFirst()) {
            #expect(upper >= lower)
        }
    }

    @Test("Quiet gets quieter and loud gets louder")
    func sCurve() {
        #expect(LevelMeterRow.exaggerate(0.1) < 0.1)
        #expect(LevelMeterRow.exaggerate(0.7) > 0.7)
    }

    @Test("Bars fit the width at the meter pitch")
    func barCount() {
        let pitch = MenuTheme.Meter.barWidth + MenuTheme.Meter.barGap
        #expect(LevelHistoryBars.barCount(for: 0) == 1)
        #expect(LevelHistoryBars.barCount(for: MenuTheme.Meter.barWidth) == 1)
        #expect(LevelHistoryBars.barCount(for: pitch * 10 - MenuTheme.Meter.barGap) == 10)
    }
}
