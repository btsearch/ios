import SwiftUI

struct MeasuredCellTitle: View {
    let azimuth: Azimuth?
    let rat: Rat
    let value: (CellField) -> Int?
    let band: String
    let brand: OperatorBrand
    let station: String
    var direction: CellDirection?

    var body: some View {
        let identifiers = identifiers
        let ownName = direction?.text ?? azimuth?.shortTitle
        let name = ownName ?? identifiers.first
        let rest = ownName == nil ? Array(identifiers.dropFirst()) : identifiers
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                if let name {
                    Text(verbatim: name)
                        .font(.title2.bold())
                        .monospacedDigit()
                }
                Text(verbatim: band)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            CoverageStationName(brand: brand, title: station)
            if !rest.isEmpty {
                GapText(String.gapJoined(rest))
                    .font(.subheadline)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var identifiers: [String] {
        [rat.cellIDField, rat.physicalIDField, rat.areaField]
            .compactMap { $0 }
            .compactMap { field in value(field).map(field.labelled) }
    }
}

struct CoverageStationName: View {
    let brand: OperatorBrand
    let title: String

    var body: some View {
        HStack(spacing: 6) {
            OperatorBadge(brand: brand, size: 16)
            Text(verbatim: title)
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }
}

extension MeasuredCellTitle {
    @MainActor
    init(_ subject: MeasuredCellSubject, catalog: Catalog) {
        switch subject {
        case let .database(station, cell):
            self.init(
                azimuth: station.azimuth(of: cell),
                rat: cell.rat,
                value: cell.value(for:),
                band: BandLabel(rat: cell.rat, band: cell.band ?? catalog.band(cell.bandId)).name,
                brand: catalog.brand(forOperatorID: station.operatorId),
                station: catalog.title(for: station)
            )
        case let .estimated(station, cell, direction):
            self.init(
                azimuth: nil,
                rat: cell.rat,
                value: cell.value(for:),
                band: BandLabel(rat: cell.rat, band: catalog.band(cell.bandId)).name,
                brand: catalog.brand(forOperatorID: station.operatorID),
                station: catalog.title(for: station),
                direction: direction
            )
        }
    }
}
