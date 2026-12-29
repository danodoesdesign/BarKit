import SwiftUI

/// A "Settings" row that expands in place, like "Other Networks" in the system
/// Wi-Fi menu, to reveal the less frequently used options.
///
/// The header, a `.menuRow` button with a chevron that rotates as it opens,
/// and the animated reveal are the reusable shell; the host supplies the body
/// through `content`, so this stays free of any one app's settings.
///
/// The accordion remembers for itself whether it is open, until it leaves the
/// menu. Pass `isExpanded` to keep that in the host instead, so the section is
/// still open after a `MenuPanel` takeover has replaced it for a while.
public struct MenuAccordion<Content: View>: View {
    private let title: String
    @ViewBuilder private let content: Content

    @State private var ownExpansion: Bool
    private let hostExpansion: Binding<Bool>?

    public init(
        title: String = "Settings",
        initiallyExpanded: Bool = false,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.content = content()
        _ownExpansion = State(initialValue: initiallyExpanded)
        hostExpansion = nil
    }

    /// An accordion whose open state the host owns.
    public init(
        title: String = "Settings",
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.content = content()
        _ownExpansion = State(initialValue: isExpanded.wrappedValue)
        hostExpansion = isExpanded
    }

    private var isExpanded: Bool { hostExpansion?.wrappedValue ?? ownExpansion }

    public var body: some View {
        VStack(alignment: .leading, spacing: MenuTheme.Metrics.sectionSpacing) {
            Button(action: toggleExpanded) {
                HStack {
                    Text(title)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(MenuTheme.Typography.chevron)
                        .foregroundStyle(.secondary)
                        // A quarter turn is geometry, not a design token.
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
            }
            .buttonStyle(.menuRow)
            .accessibilityValue(Text(verbatim: isExpanded ? "Expanded" : "Collapsed"))

            if isExpanded {
                VStack(alignment: .leading, spacing: MenuTheme.Metrics.settingSpacing) {
                    content
                }
                .padding(.top, MenuTheme.Metrics.accordionTopPadding)
                .padding(.bottom, MenuTheme.Metrics.accordionBottomPadding)
                .transition(.opacity)
            }
        }
    }

    private func toggleExpanded() {
        withAnimation(MenuTheme.Motion.quick) {
            if let hostExpansion {
                hostExpansion.wrappedValue.toggle()
            } else {
                ownExpansion.toggle()
            }
        }
    }
}

#Preview {
    @Previewable @State var isOn = true
    MenuAccordion(initiallyExpanded: true) {
        SettingRow(title: "Launch at login", isOn: $isOn)
            .padding(.horizontal, MenuTheme.Metrics.rowHorizontalPadding)
        MenuActionRow("Calibrate…", shortcutHint: "⌘K") {}
    }
    .frame(width: MenuTheme.Metrics.width)
    .padding()
}

#Preview("Open state kept by the host") {
    @Previewable @State var isExpanded = true
    VStack(alignment: .leading) {
        Text(verbatim: isExpanded ? "Open" : "Closed")
        MenuAccordion(title: "Connections", isExpanded: $isExpanded) {
            MenuActionRow("Calibrate…") {}
        }
    }
    .frame(width: MenuTheme.Metrics.width)
    .padding()
}
