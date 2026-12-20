import SwiftUI

/// A row of centre-symmetric capsule bars showing recent audio levels, newest
/// on the right: the Voice Memos and Messages waveform language, drawn in the
/// SF `waveform` bar proportions at menu scale. Fills whatever width it is
/// given; the number of bars follows from the width. Silence still draws each
/// bar as a small dot, so the row keeps its shape when nothing is happening.
///
/// Rendering is a single `Canvas` pass, so a 20 Hz refresh costs nothing.
public struct LevelHistoryBars: View {
    /// Levels 0…1, oldest first. Only the trailing `barCount` are drawn.
    let samples: [Float]
    var tint: Color
    var isActive: Bool

    public init(samples: [Float], tint: Color = .accentColor, isActive: Bool = true) {
        self.samples = samples
        self.tint = tint
        self.isActive = isActive
    }

    /// How many bars fit in a width.
    nonisolated public static func barCount(for width: CGFloat) -> Int {
        max(Int((width + MenuTheme.Meter.barGap) / (MenuTheme.Meter.barWidth + MenuTheme.Meter.barGap)), 1)
    }

    public var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let width = MenuTheme.Meter.barWidth
            let pitch = width + MenuTheme.Meter.barGap
            let count = Self.barCount(for: size.width)
            let visible = samples.suffix(count)
            let leading = count - visible.count
            let minHeight = MenuTheme.Meter.minHeight
            let maxHeight = min(MenuTheme.Meter.maxHeight, size.height)
            // Every bar carrying sound is the same colour; only silence is dimmed.
            let idle: GraphicsContext.Shading = .style(
                isActive
                    ? AnyShapeStyle(tint.opacity(MenuTheme.Meter.silentBarOpacity))
                    : AnyShapeStyle(.quaternary))
            let sound: GraphicsContext.Shading = .style(tint)

            for index in 0..<count {
                let x = CGFloat(index) * pitch
                let sample: Float =
                    index < leading ? 0 : visible[visible.index(visible.startIndex, offsetBy: index - leading)]
                let level = CGFloat(min(max(sample, 0), 1))
                let height = minHeight + level * (maxHeight - minHeight)
                let rect = CGRect(x: x, y: (size.height - height) / 2, width: width, height: height)
                context.fill(Capsule().path(in: rect), with: !isActive || sample <= 0 ? idle : sound)
            }
        }
        .frame(height: MenuTheme.Track.rowHeight)
        .accessibilityHidden(true)
    }
}

#Preview {
    let samples: [Float] = (0..<60).map { Float(abs(sin(Double($0) * 0.4)) * 0.8) }
    VStack(spacing: MenuTheme.Metrics.settingSpacing) {
        LevelHistoryBars(samples: samples)
        LevelHistoryBars(samples: [], isActive: false)
    }
    .frame(width: MenuTheme.Metrics.width - 2 * MenuTheme.Metrics.contentInset)
    .padding()
}
