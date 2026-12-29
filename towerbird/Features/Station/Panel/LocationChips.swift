import SwiftUI

struct LocationChipsRow<Chips: View>: View {
    @ViewBuilder let chips: () -> Chips

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text("At this location")
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 20)
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    chips()
                }
                .padding(.horizontal, 16)
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct LocationChip<Marks: View>: View {
    let brand: OperatorBrand
    let siteID: String
    let isCurrent: Bool
    var isDimmed = false
    @ViewBuilder let marks: () -> Marks

    var body: some View {
        HStack(spacing: 6) {
            OperatorBadge(brand: brand, size: 22)
            Text(siteID)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(idColor)
            marks()
        }
        .padding(.leading, 6)
        .padding(.trailing, 12)
        .frame(height: 36)
        .background(isCurrent ? Color.accentColor.opacity(0.14) : Color(uiColor: .secondarySystemGroupedBackground), in: .capsule)
    }

    private var idColor: Color {
        if isCurrent { return .accentColor }
        return isDimmed ? .secondary : .primary
    }
}
