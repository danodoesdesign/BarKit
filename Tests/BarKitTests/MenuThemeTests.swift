import BarKit
import Foundation
import Testing

@Suite struct MenuThemeTests {
    @Test("Hover rows land their text on the content inset")
    func insetsLineUp() {
        #expect(MenuTheme.Metrics.rowInset + MenuTheme.Metrics.rowHorizontalPadding == MenuTheme.Metrics.contentInset)
    }

    @Test("Track percent and x are inverses within the knob insets")
    func trackMaths() {
        let width: CGFloat = 200
        for percent in [0.0, 25, 50, 75, 100] {
            let x = MenuTheme.Track.x(forPercent: percent, trackWidth: width)
            #expect(abs(MenuTheme.Track.percent(forX: x, trackWidth: width) - percent) < 0.001)
        }
        #expect(MenuTheme.Track.x(forPercent: 0, trackWidth: width) == MenuTheme.Track.knobInset)
        #expect(MenuTheme.Track.x(forPercent: 100, trackWidth: width) == width - MenuTheme.Track.knobInset)
    }
}
