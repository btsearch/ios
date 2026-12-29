import CoreLocation
import SwiftUI

struct LinkedStationGroup: View {
    let linked: LinkedStation
    let station: Station?
    let siteCoordinate: CLLocationCoordinate2D

    @Environment(\.unitSystem) private var units

    var body: some View {
        CardSection(linked.title(of: station, from: siteCoordinate, units: units)) {
            NavigationLink(route: .station(.database(linked.stationID))) {
                LinkedStationRow(stationID: linked.stationID, station: station)
                    .padding(.vertical, 4)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the station.")
        }
    }
}
