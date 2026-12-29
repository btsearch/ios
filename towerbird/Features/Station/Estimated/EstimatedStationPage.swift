import SwiftUI

struct EstimatedStationPage: View {
    @Bindable var model: EstimatedStationModel
    let point: EstimatedPoint
    let station: EstimatedStation
    let show: (Int) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        let catalog = app.catalog
        let directions = (model.cells.value ?? []).measuredDirections()
        let cellDirections = directions.cellDirections()
        let details = EstimatedSiteDetails(station, names: model.placementNames)
        let identity = StationIdentity(station, hint: details.titleHint, catalog: catalog)
        let coordinate = point.coordinate
        let sites = app.mapStore.observed.estimatedSites

        ScrollViewReader { proxy in
            StationPanelPage(
                hero: StationHeroMap(station, at: point, directions: directions, catalog: catalog),
                title: catalog.title(for: station),
                identity: identity,
                shareURL: app.server.mapPage(latitude: coordinate.latitude, longitude: coordinate.longitude, zoom: 16, focus: .estimatedSite(model.siteID)),
                scroll: model.scroll,
                reload: { await model.reload(using: app) }
            ) {
                EmptyView()
            } header: {
                EstimatedStationHeader(identity: identity, details: details)
            } content: { metrics in
                EstimatedStationBody(
                    model: model,
                    point: point,
                    station: station,
                    directions: directions,
                    cellDirections: cellDirections,
                    isAtStation: details.isAtStation,
                    metrics: metrics,
                    proxy: proxy,
                    show: show
                )
            }
        }
        .opensMeasuredCell($model.openedCell) { .estimated(station, $0, cellDirections[$0.id]) }
        .onAppear { sites.openStation = station }
        .onChange(of: station) { sites.openStation = station }
        // Keeps the circle if another station's page has taken over or a page is pushed on top
        .onDisappear { if sites.openStation?.id == station.id, app.mapStore.sheetPages.path.isEmpty { sites.openStation = nil } }
    }
}
