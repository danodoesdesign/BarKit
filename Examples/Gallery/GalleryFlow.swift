import BarKit
import SwiftUI

/// The calibration flow in the gallery menu's takeover slot: two steps that
/// match a maximum and a minimum level, or the single-step "set the level"
/// variant, ending in `MenuFlowDone`. Maps `GalleryModel`'s flow state to the
/// kit's `MenuFlowStep`; the layout, buttons, and animation are the kit's.
public struct GalleryFlow: View {
    @Bindable private var model: GalleryModel

    public init(model: GalleryModel) {
        self.model = model
    }

    public var body: some View {
        switch model.flowStep {
        case .first where model.flowIsSingleStep:
            flow(
                MenuFlowStep(
                    title: "Set the level",
                    instruction: "Adjust the slider to the level you want, then apply."
                ),
                primaryTitle: "Apply",
                canCancel: false
            )
        case .first:
            flow(
                MenuFlowStep(
                    title: "Match the maximum",
                    step: 1,
                    of: 2,
                    instruction:
                        "The display is at its brightest. Adjust the slider until the two look the same, then save."
                )
            )
        case .second:
            flow(
                MenuFlowStep(
                    title: "Match the minimum",
                    step: 2,
                    of: 2,
                    note: "Maximum level saved.",
                    instruction:
                        "The display is at its dimmest. Adjust the slider again until the two look the same, then save.",
                    problem: model.flowProblem
                )
            )
        case .done:
            MenuFlowDone(
                title: model.flowIsSingleStep ? "Done" : "Calibrated",
                message: model.flowIsSingleStep
                    ? "Level applied."
                    : "Minimum level saved. The display now follows the slider."
            )
        case nil:
            EmptyView()
        }
    }

    private func flow(_ step: MenuFlowStep, primaryTitle: String = "Save", canCancel: Bool = true) -> some View {
        MenuFlowView(
            step: step,
            primary: MenuFlowAction(primaryTitle) { model.advanceFlow() },
            cancel: canCancel ? MenuFlowAction("Cancel") { model.cancelFlow() } : nil,
            isBusy: model.flowBusy
        ) {
            HStack(spacing: MenuTheme.Track.spacing) {
                TrackIcon(systemImage: "sun.max")
                    .accessibilityHidden(true)
                Slider(value: $model.flowLevel, in: 0...100)
                    .controlSize(.large)
                    .frame(height: MenuTheme.Track.rowHeight)
                    .accessibilityLabel(Text(verbatim: "Level"))
                    .accessibilityValue(Text(verbatim: "\(Int(model.flowLevel.rounded()))%"))
            }
        }
    }
}

#Preview("Step one") {
    GalleryFlow(model: .preview(.flowStepOne))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Step two with a problem") {
    GalleryFlow(model: .preview(.flowStepProblem))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Single step") {
    GalleryFlow(model: .preview(.singleStepFlow))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}

#Preview("Done") {
    GalleryFlow(model: .preview(.flowDone))
        .frame(width: MenuTheme.Metrics.width)
        .padding()
}
