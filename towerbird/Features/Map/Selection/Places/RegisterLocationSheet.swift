import SwiftUI

struct RegisterLocationSheet: View {
    let locationID: Int
    let pin: MapPin?
    let listedSiteIDs: Set<Int>?
    let fitHeight: (CGFloat) -> Void
    let close: () -> Void
    let openSite: (Int) -> Void

    @Environment(AppModel.self) private var app
    @State private var state: LoadState<OfficialLocation> = .loading

    private var location: OfficialLocation? { shownState.value }

    private var shownState: LoadState<OfficialLocation> {
        state.showingCached(app.records.registerLocations.cachedValue(for: locationID))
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
            if let address = heading?.address {
                Text(address)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        } actions: { coordinate in
            PlaceActions(coordinate: coordinate, share: PlaceActions.Share(location.map(app.server.mapPage(for:))))
        } content: {
            PlaceSheetRows(state: shown, retry: load) { location in
                sites(location)
            }
        }
        .task(id: locationID) { await load() }
    }

    private var heading: PlaceHeading? {
        location.flatMap { app.catalog.placeLookup.heading(of: $0) } ?? pin?.heading
    }

    @ViewBuilder
    private func sites(_ location: OfficialLocation) -> some View {
        let list = listedSites(location)
        if list.isEmpty {
            Text("No permits")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
        } else {
            PlaceRowsCard(items: list, open: { open($0, at: location) }) { site in
                siteRow(site)
            }
        }
    }

    private func siteRow(_ site: OfficialSite) -> some View {
        let permits = site.permits ?? []

        return PlaceRow(brand: app.catalog.brand(forOperatorID: site.operatorId), name: app.catalog.operatorName(site.operatorId), siteID: site.code) {
            if let status = StatusLabel.flagged(site) {
                StatusTag(label: status)
            }
            if site.isExpired {
                Text(OfficialSite.expiredTitle)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.red)
            }
        } lines: {
            Text("\(permits.count) permits")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if let technologies = app.catalog.technologySummary(of: permits, nameFont: .subheadline.weight(.semibold)) {
                Text(technologies)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }

    private func listedSites(_ location: OfficialLocation) -> [OfficialSite] {
        app.catalog.sortedByBrand((location.sites ?? []).filter { listedSiteIDs?.contains($0.id) ?? true })
    }

    private func open(_ site: OfficialSite, at location: OfficialLocation) {
        if app.records.officialSites.cachedValue(for: site.id) == nil {
            app.records.store(site.placed(at: location))
        }
        openSite(site.id)
    }

    private func load() async {
        await $state.load(locationID, cached: app.records.registerLocations.cachedValue(for: locationID)) {
            try await app.records.registerLocations.value(for: locationID)
        }
    }
}
