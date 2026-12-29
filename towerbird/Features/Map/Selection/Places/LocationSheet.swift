import os
import SwiftUI

struct LocationSheet: View {
    let locationID: Int
    let pin: MapPin?
    let listedStationIDs: Set<Int>?
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void
    let openStation: (Int) -> Void

    @Environment(AppModel.self) private var app
    @State private var state: LoadState<Location> = .loading
    @State private var photos: [Photo] = []

    private var location: Location? { shownState.value }

    private var shownState: LoadState<Location> {
        state.showingCached(app.records.locations.cachedValue(for: locationID))
    }

    var body: some View {
        let heading = self.heading
        let shown = shownState
        PlaceSheet(
            heading: heading,
            coordinate: location?.coordinate ?? pin?.coordinate,
            isLoading: shown.isLoading,
            close: close,
            fitHeight: fitHeight
        ) {
            if let structure = describedStructure {
                StructureAddressLine(
                    address: heading?.address,
                    structure: structure,
                    ownerBrand: location?.structure?.owner.flatMap { app.catalog.ownerBrand($0) },
                    ownerBadgeSize: 18
                )
            } else if let address = heading?.address {
                Text(address)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } actions: { coordinate in
            PlaceActions(coordinate: coordinate, share: PlaceActions.Share(app.server.locationPage(locationID))) {
                PhotosAction(photos: photos)
            }
            .animation(.snappy, value: photos.isEmpty)
        } content: {
            PlaceSheetRows(state: shown, retry: load) { location in
                let list = sortedStations(location)
                VStack(spacing: 12) {
                    stations(list)
                    plannedEMF(list)
                }
            }
        }
        .task(id: locationID) { await load() }
        .task(id: locationID) { await loadPhotos() }
    }

    private var heading: PlaceHeading? {
        location.flatMap { app.catalog.placeLookup.heading(of: $0) } ?? pin?.heading
    }

    private var describedStructure: StructureSummary? {
        guard let location else { return nil }
        let structure = StructureSummary(location.structure)
        return structure.isEmpty ? nil : structure
    }

    @ViewBuilder
    private func stations(_ list: [Station]) -> some View {
        if list.isEmpty {
            Text("No stations")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        } else {
            PlaceRowsCard(items: list, open: { openStation($0.id) }) { station in
                stationRow(station, among: list)
            }
        }
    }

    @ViewBuilder
    private func plannedEMF(_ list: [Station]) -> some View {
        let entries = app.mapStore.plannedEMFEntries(forStationIDs: Set(list.map(\.id)))
        if !entries.isEmpty {
            PlannedEMFLocationGroup(entries: entries)
        }
    }

    private func stationRow(_ station: Station, among list: [Station]) -> some View {
        StationPlaceRow(station: station, identifiers: identifiers(for: station, among: list)) {
            if let badge = VirtualStationBadge(station, among: list, catalog: app.catalog, openHost: openStation) {
                badge
                    .fixedSize()
            }
        }
    }

    private func identifiers(for station: Station, among stations: [Station]) -> String? {
        if let hostID = station.hostStationId {
            guard let host = stations.first(where: { $0.id == hostID }) else { return nil }
            return String(localized: "Hosted on \(app.catalog.title(for: host))")
        }
        let cells = station.cells ?? []
        guard !cells.isEmpty else { return station.identifier(.operatorName) }
        return String.gapJoined(cells.soleNodeLabel, String(localized: "\(cells.count) cells"))
    }

    private func sortedStations(_ location: Location) -> [Station] {
        app.catalog.sortedForLocation((location.stations ?? []).filter { listedStationIDs?.contains($0.id) ?? true })
    }

    private func loadPhotos() async {
        do {
            photos = try await app.service.photos(locationID: locationID)
        } catch is CancellationError {
            return
        } catch {
            photos = []
            Logger.map.error("Location photos not shown: \(error.localizedDescription)")
        }
    }

    private func load() async {
        await $state.load(locationID, cached: app.records.locations.cachedValue(for: locationID)) {
            try await app.records.locations.value(for: locationID)
        }
    }
}

private struct PhotosAction: View {
    let photos: [Photo]

    @Environment(AppModel.self) private var app
    @State private var viewerIndex: Int?

    var body: some View {
        if !photos.isEmpty {
            Button { viewerIndex = 0 } label: {
                Label("\(photos.count) photos", systemImage: "photo.on.rectangle")
            }
            .transition(.opacity)
            .photoViewer(index: $viewerIndex) {
                photos.map { photo in PhotoViewer.Item(photo: photo, context: nil, operatorName: { app.catalog.operatorName($0) }) }
            }
        }
    }
}

private extension Collection<Cell> {
    var soleNodeLabel: String? {
        let enbs = nodes(.enbid)
        let gnbs = nodes(.gnbid)
        if enbs.count == 1, let enb = enbs.first { return CellField.enbid.labelled(enb) }
        if enbs.isEmpty, gnbs.count == 1, let gnb = gnbs.first { return CellField.gnbid.labelled(gnb) }
        return nil
    }
}
