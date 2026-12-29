import SwiftUI

struct StationPlaceRow<Badge: View>: View {
    let station: Station
    var identifiers: String?
    @ViewBuilder let badge: () -> Badge

    @Environment(AppModel.self) private var app

    var body: some View {
        let catalog = app.catalog
        PlaceRow(
            brand: catalog.brand(forOperatorID: station.operatorId),
            name: catalog.operatorName(for: station),
            siteID: station.displayID,
            networkCode: catalog.networkCode(of: station),
            networks: StationNetworks(catalog: catalog, station: station).networks(of: station)
        ) {
            badge()
            if let status = StatusLabel.flagged(station) {
                StatusTag(label: status)
            }
        } lines: {
            if let technologies = catalog.technologySummary(of: station, nameFont: .subheadline.weight(.semibold)) {
                Text(technologies)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            if let identifiers {
                GapText(identifiers)
                    .font(.footnote)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
        }
    }
}
