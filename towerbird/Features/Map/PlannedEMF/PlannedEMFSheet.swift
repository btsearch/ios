import SwiftUI

struct PlannedEMFSheet: View {
    let spotID: String
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        let shownSpot = app.mapStore.plannedEMFSpot(spotID)
        let heading = Self.heading(of: shownSpot?.entries.first?.location)
        PlaceSheet(
            heading: heading,
            coordinate: shownSpot?.coordinate,
            isLoading: shownSpot == nil,
            close: close,
            fitHeight: fitHeight
        ) {
            if let address = heading.address {
                Text(address)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } actions: { coordinate in
            PlaceActions(coordinate: coordinate, share: .hidden)
        } content: {
            if let spot = shownSpot {
                VStack(spacing: 12) {
                    ForEach(Array(spot.entries.enumerated()), id: \.offset) { index, entry in
                        PlannedEMFDetails(entry: entry, showsTitle: index == 0)
                    }
                }
            } else {
                PlaceSheetProgress()
            }
        }
        .environment(\.cardSurface, .glass)
    }

    private static func heading(of place: PlannedEMFMeasurement.Place?) -> PlaceHeading {
        guard let city = place?.city else { return PlaceHeading(title: place?.address ?? String(localized: "Planned EMF")) }
        return PlaceHeading(title: city, address: place?.address)
    }
}

private struct PlannedEMFDetails: View {
    let entry: PlannedEMFMeasurement
    let showsTitle: Bool

    @Environment(AppModel.self) private var app

    var body: some View {
        if showsTitle {
            CardSection("Planned EMF") { rows }
        } else {
            CardSection { rows }
        }
    }

    @ViewBuilder
    private var rows: some View {
        DetailRow("Operator") {
            HStack(spacing: 8) {
                OperatorBadge(brand: app.catalog.brand(forOperatorID: entry.operatorId), size: 20)
                Text(verbatim: app.catalog.operatorNameOrUnknown(entry.operatorId))
            }
        }
        if let siteID = entry.siteId {
            DetailRow("Site ID", value: siteID)
        }
        if let period = entry.period {
            DetailRow("Measurement period", value: period)
        }
        if let laboratory = entry.laboratoryText {
            DetailRow("Laboratory", value: laboratory)
        }
    }
}
