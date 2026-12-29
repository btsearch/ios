import SwiftUI

struct RegisterSiteRowLabel: View {
    let site: OfficialSite
    var freeText = ""
    var badgeSize: CGFloat = 32

    @Environment(Catalog.self) private var catalog

    var body: some View {
        let marks = freeText.isEmpty ? [] : [freeText]

        StationRowLayout(
            brand: catalog.brand(forOperatorID: site.operatorId),
            badgeSize: badgeSize,
            title: StationTitle(operatorName: catalog.operatorName(site.operatorId), siteID: site.code, marks: marks)
        ) {
            Text(verbatim: catalog.registerName(of: site))
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .fixedSize()
            if let status = StatusLabel.flagged(site) {
                StatusTag(label: status)
            }
        } lines: {
            if let place = StationRowLabel.placeLine(city: site.location?.city, address: site.location?.address, marks: marks) {
                Text(place)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } trailing: {
            if let permit = matchedPermitNumber {
                Text(SearchHighlight.marked(permit, firstOf: marks, tint: .accentColor))
                    .font(.footnote)
                    .monospaced()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }

    private var matchedPermitNumber: String? {
        guard !freeText.isEmpty else { return nil }
        return site.permits?.compactMap(\.number).first { $0.range(of: freeText, options: .caseInsensitive) != nil }
    }
}
