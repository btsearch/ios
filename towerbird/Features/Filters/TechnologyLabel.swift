import SwiftUI

struct TechnologyLabel: View {
    let generation: String
    let name: String

    private static let badgeWidth: CGFloat = 34
    private static let spacing: CGFloat = 10
    static let nameInset = badgeWidth + spacing

    var body: some View {
        HStack(spacing: Self.spacing) {
            Text(generation)
                .font(.footnote.weight(.bold))
                .monospacedDigit()
                .foregroundStyle(Color.secondary)
                .frame(minWidth: Self.badgeWidth, minHeight: 22)
                .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 6, style: .continuous))
            Text(name)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(generation) \(name)"))
    }
}
