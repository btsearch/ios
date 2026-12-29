import Foundation
import Observation

@MainActor
@Observable
final class RegisterSiteModel: StationPanelModel {
    let siteID: Int
    let following: StationFollowing
    let emfReports: EMFReports
    let scroll = StationScroll()

    private(set) var site: LoadState<OfficialSite>
    var actionError: String?
    var newStation: NewStationEditor?

    private(set) var isSiteFresh = false

    init(siteID: Int, cached: OfficialSite?) {
        self.siteID = siteID
        following = StationFollowing(target: .register(siteID))
        emfReports = EMFReports(target: .register(siteID))
        site = cached.map { .loaded($0) } ?? .loading
    }

    var record: LoadState<OfficialSite> { site }

    func registerName(catalog: Catalog) -> String {
        site.value.map(catalog.registerName(of:)) ?? catalog.sharedRegisterName
    }

    func counterpart(switchedFrom: StationTarget?) -> StationTarget? {
        (site.value?.stationId ?? switchedFrom?.stationID).map(StationTarget.database)
    }

    func load(service: TowerbirdService, catalog: Catalog, records: RecordCache) async {
        await loadSite(service: service, catalog: catalog, records: records, refresh: false)
    }

    func reload(service: TowerbirdService, catalog: Catalog, records: RecordCache, signedIn: Bool) async {
        async let account: Void = following.refresh(service: service, signedIn: signedIn)
        await loadSite(service: service, catalog: catalog, records: records, refresh: true)
        await account
    }

    private func loadSite(service: TowerbirdService, catalog: Catalog, records: RecordCache, refresh: Bool) async {
        if refresh || !isSiteFresh {
            if site.value != nil { records.officialSites.remove(siteID) }
            site = site.retrying
            guard let result = await LoadState<OfficialSite>.result(of: { try await records.officialSites.value(for: siteID) }) else { return }
            switch result {
            case .success: isSiteFresh = true
            case let .failure(error): if refresh, site.value != nil { actionError = error.localizedDescription }
            }
            site = site.settled(by: result)
        }
        guard let loaded = site.value else { return }
        async let station: Void = warmUpLinkedStation(loaded.stationId, records: records)
        await emfReports.refresh(isShown: catalog.capabilities(of: loaded).showsEMFReports, force: refresh, service: service)
        await station
    }

    private func warmUpLinkedStation(_ id: Int?, records: RecordCache) async {
        guard let id, records.stations.cachedValue(for: id) == nil else { return }
        _ = try? await records.stations.value(for: id)
    }
}
