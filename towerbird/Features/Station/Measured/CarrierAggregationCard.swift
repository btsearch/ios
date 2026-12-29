import SwiftUI

struct CarrierAggregationCard: View {
    let aggregation: CarrierAggregation

    var body: some View {
        MeasuredCard {
            ForEach(aggregation.bands) { AggregatedBandRow(band: $0) }
        } header: {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline, spacing: 12) {
                    title
                    Spacer(minLength: 0)
                    count
                }
                VStack(alignment: .leading, spacing: 2) {
                    title
                    count
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
        }
    }

    private var title: some View { MeasuredCardTitle("Carrier aggregation") }

    @ViewBuilder
    private var count: some View {
        if aggregation.bandCount > 1 {
            Text("up to \(aggregation.bandCount) bands at once")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

private struct AggregatedBandRow: View {
    let band: CarrierAggregation.BandUse

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let isStacked = dynamicTypeSize.isAccessibilitySize
        let layout = isStacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 2))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: 12))
        layout {
            Text(verbatim: band.label.name)
                .fixedSize(horizontal: !isStacked, vertical: true)
            if !isStacked { Spacer(minLength: 0) }
            VStack(alignment: isStacked ? .leading : .trailing, spacing: 1) {
                if !band.physicalIDs.isEmpty {
                    Text(verbatim: "\(CellField.pci.label) \(Self.list(band.physicalIDs))")
                }
                if !band.otherStationIDs.isEmpty {
                    Text("from other stations: PCI \(Self.list(band.otherStationIDs))")
                        .font(.footnote)
                }
            }
            .foregroundStyle(.secondary)
            .multilineTextAlignment(isStacked ? .leading : .trailing)
        }
        .monospacedDigit()
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private static func list(_ ids: [Int]) -> String {
        ids.map(String.init).joined(separator: ", ")
    }
}
