import SwiftUI

struct SettingsIcon: View {
    let systemImage: String
    let color: Color

    static let baseSize: CGFloat = 30

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .body) private var size: CGFloat = SettingsIcon.baseSize

    private static let darkTile = LinearGradient(colors: [Color(white: 0.22), Color(white: 0.11)], startPoint: .top, endPoint: .bottom)

    var body: some View {
        let isDark = colorScheme == .dark
        let shape = RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
        Image(systemName: systemImage)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(isDark ? AnyShapeStyle(color.gradient) : AnyShapeStyle(Color.white))
            .frame(width: size, height: size)
            .background(isDark ? AnyShapeStyle(Self.darkTile) : AnyShapeStyle(color.gradient), in: shape)
            .overlay { shape.strokeBorder(Color.white.opacity(isDark ? 0.1 : 0), lineWidth: 0.5) }
            .accessibilityHidden(true)
    }
}

struct SettingsLabel: View {
    private let title: Text
    private let systemImage: String
    private let color: Color

    init(_ titleKey: LocalizedStringKey, systemImage: String, color: Color) {
        title = Text(titleKey)
        self.systemImage = systemImage
        self.color = color
    }

    var body: some View {
        Label {
            title.foregroundStyle(Color.primary)
        } icon: {
            SettingsIcon(systemImage: systemImage, color: color)
        }
    }
}

extension View {
    func readableFormWidth() -> some View {
        modifier(ReadableFormWidth())
    }
}

private struct ReadableFormWidth: ViewModifier {
    @State private var margin: CGFloat = 0

    private static let widest: CGFloat = 600

    func body(content: Content) -> some View {
        content
            .safeAreaPadding(.horizontal, margin)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { margin = max(($0 - Self.widest) / 2, 0) }
    }
}

struct ExternalLinkLabel<Title: View>: View {
    private let title: Title

    init(@ViewBuilder title: () -> Title) {
        self.title = title()
    }

    var body: some View {
        HStack {
            title
                .foregroundStyle(Color.primary)
            Spacer(minLength: 8)
            Image(systemName: "arrow.up.forward")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color(uiColor: .tertiaryLabel))
                .accessibilityHidden(true)
        }
    }
}
