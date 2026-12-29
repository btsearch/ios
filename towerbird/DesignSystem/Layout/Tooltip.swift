import SwiftUI

extension View {
    func tooltip(_ text: String?) -> some View {
        modifier(Tooltip(text: text))
    }

    @ViewBuilder
    fileprivate func tooltip(_ text: String?, isPresented: Binding<Bool>) -> some View {
        if let text {
            popover(isPresented: isPresented) {
                TooltipContent(text: text)
            }
        } else {
            self
        }
    }

    // Wrapping text can't take a gesture, so the tap arrives as a link from `linkToTooltip()`
    func tooltipLinks(_ text: String?) -> some View {
        modifier(TooltipLinks(text: text))
    }

    @ViewBuilder
    func optionalHelp(_ text: String?) -> some View {
        if let text {
            help(text)
        } else {
            self
        }
    }
}

private struct Tooltip: ViewModifier {
    let text: String?
    @State private var isPresented = false

    @ViewBuilder
    func body(content: Content) -> some View {
        if let text {
            Button { isPresented = true } label: { content }
                .buttonStyle(.plain)
                .tooltip(text, isPresented: $isPresented)
        } else {
            content
        }
    }
}

struct TooltipHoldButton<Label: View>: View {
    let tooltip: String
    let action: () -> Void
    @ViewBuilder let label: Label

    @State private var isPressed = false
    @State private var isPresented = false

    private static var holdDuration: Duration { .milliseconds(500) }

    var body: some View {
        Button {
            // Letting go after a hold is a tap for the button too
            if !isPresented { action() }
        } label: {
            label
        }
        .buttonStyle(PressReportingStyle(isPressed: $isPressed))
        .task(id: isPressed) {
            guard isPressed else { return }
            try? await Task.sleep(for: Self.holdDuration)
            if !Task.isCancelled { isPresented = true }
        }
        .tooltip(tooltip, isPresented: $isPresented)
    }
}

private struct PressReportingStyle: ButtonStyle {
    @Binding var isPressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1)
            .onChange(of: configuration.isPressed) { _, pressed in isPressed = pressed }
    }
}

extension AttributedString {
    mutating func linkToTooltip() {
        self.link = TooltipLinks.url
    }
}

private struct TooltipLinks: ViewModifier {
    let text: String?

    static let url = URL(string: "towerbird-tooltip:open")

    @State private var isPresented = false

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                guard url == Self.url else { return .systemAction }
                isPresented = true
                return .handled
            })
            .tooltip(text, isPresented: $isPresented)
    }
}

private struct TooltipContent: View {
    let text: String

    private static let maxTextWidth: CGFloat = 260

    var body: some View {
        CappedWidth(maxWidth: Self.maxTextWidth) {
            Text(text)
                .font(.footnote)
                // The popover inherits the anchor's style, often secondary or a status colour
                .foregroundStyle(Color.primary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .presentationCompactAdaptation(.popover)
    }
}

private struct CappedWidth: Layout {
    let maxWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let text = subviews.first else { return .zero }
        let width = min(text.sizeThatFits(.unspecified).width, maxWidth)
        return text.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(width: bounds.width, height: bounds.height))
    }
}
