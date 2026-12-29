import CoreLocation
import SwiftUI

extension EnvironmentValues {
    @Entry var isOverMap: Bool = false
}

struct StationPlace {
    let coordinate: CLLocationCoordinate2D
    var isApproximate = false
    var precisionMeters: Int?
    let region: String?
    let countryCode: String?
    let selection: MapSelection
    var stationID: Int?
    var offersDirections = true
}

extension StationPlace {
    @MainActor
    init?(_ station: Station, catalog: Catalog) {
        guard let location = station.location else { return nil }
        self.init(
            coordinate: location.coordinate,
            region: catalog.placeLookup.regionName(of: location),
            countryCode: catalog.countries.count > 1 ? catalog.countryCode(of: station) : nil,
            selection: .location(location.id),
            stationID: station.id
        )
    }

    @MainActor
    init?(_ site: OfficialSite, catalog: Catalog) {
        guard let location = site.location else { return nil }
        self.init(
            coordinate: location.coordinate,
            precisionMeters: location.precisionMeters,
            region: catalog.placeLookup.regionName(of: location),
            countryCode: catalog.countries.count > 1 ? catalog.countryCode(of: site) : nil,
            selection: .register(location.id)
        )
    }
}

struct StationPlaceCard<Rows: View>: View {
    let place: StationPlace?
    let displayID: String?
    @ViewBuilder let rows: () -> Rows

    @Environment(AppModel.self) private var app
    @Environment(\.isOverMap) private var isOverMap

    var body: some View {
        CardSection {
            if let place {
                CoordinatesRow(coordinate: place.coordinate, precisionMeters: place.precisionMeters, isApproximate: place.isApproximate)
                if let region = place.region {
                    regionRow(region, countryCode: place.countryCode)
                }
            }
            if let displayID {
                DetailRow("Station ID", value: displayID, monospaced: true)
            }
            rows()
            if let place {
                if !isOverMap {
                    Button {
                        app.showOnMap(.place(place.coordinate, framing: .place, select: place.selection, station: place.stationID))
                    } label: {
                        Label("Show on Map", systemImage: "map")
                            .foregroundStyle(.tint)
                    }
                    .buttonStyle(.plain)
                }
                if place.offersDirections {
                    DirectionsButton(coordinate: place.coordinate)
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func regionRow(_ name: String, countryCode: String?) -> some View {
        DetailRow(String(localized: "label-region", defaultValue: "Region", comment: "Label for the region a station is in, in its details")) {
            HStack(spacing: 6) {
                if let countryCode {
                    CountryCodeTile(code: countryCode)
                }
                Text(verbatim: name)
            }
        }
    }
}

private struct CountryCodeTile: View {
    let code: String

    var body: some View {
        Text(verbatim: code.uppercased())
            .font(.caption2.weight(.bold))
            .tracking(0.4)
            .foregroundStyle(.primary)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color(uiColor: .tertiarySystemFill), in: .rect(cornerRadius: 4, style: .continuous))
            .accessibilityLabel(Country.name(for: code))
    }
}
