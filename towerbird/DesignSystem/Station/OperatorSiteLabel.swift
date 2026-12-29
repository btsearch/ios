import SwiftUI

struct OperatorSiteLabel: View {
    let operatorID: Int?
    let siteID: String

    @Environment(Catalog.self) private var catalog

    var body: some View {
        HStack(spacing: 5) {
            OperatorBadge(brand: catalog.brand(forOperatorID: operatorID), size: 16)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }
            Text("\(Text(catalog.operatorName(operatorID))) \(Text(siteID).fontWeight(.semibold).monospacedDigit())")
                .lineLimit(1)
        }
    }
}
