import SwiftUI

struct SplitStationPage: View {
    let model: EstimatedStationModel
    let stations: [EstimatedStation]
    let before: EstimatedPoint?

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units

    var body: some View {
        let catalog = app.catalog
        let former = before?.station(ofSite: model.siteID)
        let named = former ?? stations[0]
        let identity = StationIdentity(named, hint: String(localized: "Position calculated from measurements"), catalog: catalog)

        StationPanelPage(
            hero: before.flatMap { point in
                former.map { StationHeroMap($0, at: point, directions: [], showsRadius: false, catalog: catalog) }
            },
            title: catalog.title(for: named),
            identity: identity,
            shareURL: nil,
            scroll: model.scroll,
            reload: { await model.reload(using: app) }
        ) {
            EmptyView()
        } header: {
            EstimatedStationHeader(identity: identity)
        } content: { _ in
            VStack(spacing: 18) {
                NoticeCard(
                    title: Text("This station is in \(stations.count) places now"),
                    message: Text("New measurements changed the estimate."),
                    systemImage: "info.circle",
                    tint: .accentColor
                )
                .padding(.horizontal, 16)
                CardSection {
                    ForEach(stations) { station in
                        NavigationLink(route: .station(station.target)) {
                            EstimatedStationRow(station: station, distance: distance(to: station))
                                .padding(.vertical, 4)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Opens the station.")
                    }
                }
                .environment(\.cardDividerInset, PlaceRowLayout.dividerInset)
            }
            .padding(.bottom, 32)
        }
    }

    private func distance(to station: EstimatedStation) -> String? {
        before.map { Formatting.distance(Geodesy.distance($0.coordinate, station.named.coordinate), units: units) }
    }
}
