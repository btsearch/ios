import SwiftUI

struct EstimatedStationBody: View {
    @Bindable var model: EstimatedStationModel
    let point: EstimatedPoint
    let station: EstimatedStation
    let directions: [MeasuredDirection]
    let cellDirections: [Int: CellDirection]
    let isAtStation: Bool
    let metrics: StationPanelMetrics
    let proxy: ScrollViewProxy
    let show: (Int) -> Void

    @Environment(AppModel.self) private var app

    var body: some View {
        VStack(spacing: 0) {
            if point.stations.count > 1 {
                EstimatedNeighbourChips(stations: point.stations, currentID: station.id, show: show)
                    .padding(.bottom, 18)
            }
            if let linked = station.linked {
                LinkedStationGroup(linked: linked, station: model.linkedStation, siteCoordinate: station.named.coordinate)
                    .padding(.bottom, 18)
            }
        }

        if directions.isEmpty {
            VStack(spacing: 22) { details }
                .padding(.bottom, 32)
        } else {
            StationTabsSection(tabs: EstimatedStationTab.allCases, selection: $model.tab, title: \.title, metrics: metrics, proxy: proxy) {
                VStack(spacing: 22) {
                    switch model.tab {
                    case .details: details
                    case .directions: MeasuredDirectionsTab(directions: directions, brand: app.catalog.brand(forOperatorID: station.operatorID))
                    }
                }
            }
        }
    }

    private var details: some View {
        let sections = CellSection.make(measured: model.cells.value ?? [], directions: cellDirections, catalog: app.catalog)
        return StationDetailsColumns(sections: sections, isWide: metrics.isWide) {
            overview
        } cells: { sections in
            EstimatedStationCells(model: model, station: station, sections: sections, isShared: isShared)
        }
    }

    @ViewBuilder
    private var overview: some View {
        StationPlaceCard(place: StationPlace(station, isAtStation: isAtStation, catalog: app.catalog), displayID: nil) {
            if let measurements {
                DetailRow("Measurements", value: measurements)
            }
        }

        if offersCoverage, let days = station.sightings?.summary {
            MeasuredCoverageRow(days: days) { app.showOnMap(.estimatedCoverage(station)) }
        }
    }

    private var isShared: Bool {
        app.catalog.sharesObservations(app.catalog.countryCode(of: station))
    }

    private var offersCoverage: Bool {
        let hasCells = model.cells.value.map { !$0.isEmpty } ?? (isShared && !station.cells.isEmpty)
        return hasCells && app.mapStore.observed.canDrawCoverage(of: station)
    }

    private var measurements: String? {
        let evidence = station.named.evidence
        let places = evidence?.places.map { String(localized: "\($0) places", comment: "How many places a station was measured in") }
        let days = evidence?.days.map { String(localized: "\($0) days", comment: "On how many days a station was measured") }
        return String.commaJoined(places, days).nonBlankValue
    }
}
