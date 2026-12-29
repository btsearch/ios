import CoreLocation
import os
import SwiftUI

struct EstimatedSiteSheet: View {
    let siteID: Int
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void
    let open: (StationTarget) -> Void

    @Environment(AppModel.self) private var app
    @State private var names = PlacementNames()

    var body: some View {
        let point = app.mapStore.observed.estimatedSites.point(ofSite: siteID)
        let details = point.map { EstimatedSiteDetails($0.lead, names: names) }
        PlaceSheet(
            heading: point.map { PlaceHeading(title: $0.title) },
            coordinate: point?.coordinate,
            isLoading: point == nil,
            close: close,
            fitHeight: fitHeight,
            isApproximate: details?.isAtStation == false,
            titleNote: point?.stations.count == 1 ? details.map { PlaceTitleNote(text: String(localized: "Estimated"), hint: $0.titleHint) } : nil
        ) {
            if let details { EstimatedPlacementLines(details: details) }
        } actions: { coordinate in
            if let point {
                actions(point, at: coordinate)
            }
        } content: {
            if let point, let details {
                content(point, details: details)
            } else {
                PlaceSheetProgress()
            }
        }
        .environment(\.cardSurface, .glass)
        .onAppear { app.mapStore.observed.estimatedSites.openStation = nil }
        .task(id: point?.lead.named) {
            guard let site = point?.lead.named else { return }
            let loaded = await PlacementNames.load(for: site, catalog: app.catalog, records: app.records)
            if !Task.isCancelled { names = loaded }
        }
    }

    private func actions(_ point: EstimatedPoint, at coordinate: CLLocationCoordinate2D) -> some View {
        let site = point.lead.named
        let link = app.server.mapPage(latitude: site.latitude, longitude: site.longitude, zoom: 16, focus: .estimatedSite(site.id))
        let covered = app.mapStore.observed.coveredStation(at: point)
        return PlaceActions(coordinate: coordinate, share: .hidden, titleLines: covered == nil ? 1 : 2, offersDirections: !site.hasTooFewReadings) {
            if let covered {
                CoverageActionButton(place: CoveragePlace(covered))
            }
            ShareLink(item: link, subject: Text(verbatim: point.title)) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }

    private func content(_ point: EstimatedPoint, details: EstimatedSiteDetails) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            PlaceRowsCard(items: point.stations, open: { open($0.target) }) { station in
                EstimatedStationRow(station: station, networks: app.catalog.guestNetworks(of: station))
            }
            if let suggested = point.stations.compactMap(\.linked).first(where: { !$0.isMatched }) {
                SuggestedStationGroup(linked: suggested, siteCoordinate: point.coordinate) { open(.database(suggested.stationID)) }
                    .padding(.top, 16)
            }
            SheetNotes { EstimatedMeasurementNotes(details: details) }
        }
    }
}

private struct SuggestedStationGroup: View {
    private struct Item: Identifiable {
        let id: Int
    }

    let linked: LinkedStation
    let siteCoordinate: CLLocationCoordinate2D
    let open: () -> Void

    @Environment(AppModel.self) private var app
    @Environment(\.unitSystem) private var units
    @State private var station: Station?

    private var stationID: Int { linked.stationID }

    var body: some View {
        let loaded = station?.id == stationID ? station : nil
        let shown = loaded ?? app.records.stations.cachedValue(for: stationID)
        VStack(alignment: .leading, spacing: 8) {
            Text(verbatim: linked.title(of: shown, from: siteCoordinate, units: units))
                .font(.subheadline.weight(.semibold))
                .padding(.horizontal, 20)
                .accessibilityAddTraits(.isHeader)
            PlaceRowsCard(items: [Item(id: stationID)], open: { _ in open() }) { _ in
                LinkedStationRow(stationID: stationID, station: shown)
            }
        }
        .task(id: stationID) { await load() }
    }

    private func load() async {
        do {
            station = try await app.records.stations.value(for: stationID)
        } catch is CancellationError {
            return
        } catch {
            Logger.map.error("Suggested station not loaded: \(error.localizedDescription)")
        }
    }
}
