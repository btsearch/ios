import SwiftUI

struct PlannedEMFLocationGroup: View {
    let entries: [PlannedEMFMeasurement]

    @Environment(AppModel.self) private var app

    var body: some View {
        CardSection("Planned EMF") {
            ForEach(Array(entries.enumerated()), id: \.offset) { _, entry in
                row(entry)
            }
        }
        .environment(\.cardSurface, .glass)
        .environment(\.cardDividerInset, PlaceRowLayout.dividerInset)
    }

    private func row(_ entry: PlannedEMFMeasurement) -> some View {
        let operatorLine = [app.catalog.operatorNameOrUnknown(entry.operatorId), entry.siteId].compactMap { $0 }.joined(separator: " ")
        let period = entry.period
        return HStack(spacing: 12) {
            PlannedEMFMark(color: app.catalog.brand(forOperatorID: entry.operatorId).color)
                .frame(width: PlaceRowLayout.badgeSize, height: PlaceRowLayout.badgeSize)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: period ?? operatorLine)
                    .font(.body.weight(.semibold))
                if period != nil {
                    Text(verbatim: operatorLine)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                if let laboratory = entry.laboratoryText {
                    Text(verbatim: laboratory)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct PlannedEMFMark: View {
    let color: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 2)
            .stroke(color, lineWidth: 2.6)
            .frame(width: 18, height: 18)
            .accessibilityHidden(true)
    }
}
