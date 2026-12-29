import CoreLocation
import SwiftUI

struct ListMapPreview: View {
    let places: [Place]
    let open: () -> Void

    private static let height: CGFloat = 180
    private static let edgePadding = 0.15

    struct Place: Identifiable {
        let id: StationTarget
        let coordinate: CLLocationCoordinate2D
        let look: MarkerLook
    }

    @MainActor
    static func places(of entries: [ListEntry], catalog: Catalog) -> [Place] {
        let stations = entries.compactMap(\.station).compactMap { station in station.location.map { (station: station, location: $0) } }
        let sites = entries.compactMap(\.site).compactMap { site in site.location.map { (site: site, location: $0) } }
        let databasePlaces = Dictionary(grouping: stations) { $0.location.id }
            .sorted { $0.key < $1.key }
            .map { _, members in
                Place(
                    id: .database(members[0].station.id),
                    coordinate: members[0].location.coordinate,
                    look: MarkerLook(stations: members.map(\.station)) { catalog.brand(forOperatorID: $0) }
                )
            }
        let registerPlaces = Dictionary(grouping: sites) { $0.location.id }
            .sorted { $0.key < $1.key }
            .map { _, members in
                Place(id: .register(members[0].site.id), coordinate: members[0].location.coordinate, look: MarkerLook(brands: members.map { catalog.brand(forOperatorID: $0.site.operatorId) }))
            }
        return databasePlaces + registerPlaces
    }

    var body: some View {
        if let box = BBox(enclosing: places.map(\.coordinate)) {
            Button(action: open) {
                StillMap { MapFrame(fitting: box, padding: Self.edgePadding, in: $0) } overlay: { frame in
                    ForEach(places) { place in
                        MarkerDot(look: place.look, isSelected: false)
                            .position(frame.point(of: place.coordinate))
                    }
                }
                .frame(height: Self.height)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Map of the list's stations")
            .accessibilityHint("Shows the list on the map.")
            .overlay(alignment: .bottomLeading) { StillMapCredits() }
        }
    }
}
