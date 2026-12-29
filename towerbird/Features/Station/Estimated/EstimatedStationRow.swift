import SwiftUI

struct EstimatedStationRow: View {
    let station: EstimatedStation
    var networks: [SharedNetwork] = []
    var distance: String?

    @Environment(AppModel.self) private var app

    var body: some View {
        let catalog = app.catalog
        PlaceRow(
            brand: catalog.brand(forOperatorID: station.operatorID),
            name: catalog.operatorNameOrUnknown(station.operatorID),
            siteID: station.title,
            networks: networks
        ) {
            EmptyView()
        } lines: {
            if let distance {
                Text("\(distance) away")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            if let technologies = catalog.technologySummary(of: station, nameFont: .subheadline.weight(.semibold)) {
                Text(technologies)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}
