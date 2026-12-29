import Foundation
import Observation

@MainActor
@Observable
final class RecordCache {
    struct AntennaTableKey: Hashable, Sendable {
        let target: StationTarget
        let reportURL: String
    }

    let locations: ExpiringCache<Int, Location>
    let registerLocations: ExpiringCache<Int, OfficialLocation>
    let stations: ExpiringCache<Int, Station>
    let officialSites: ExpiringCache<Int, OfficialSite>
    let antennaTables: ExpiringCache<AntennaTableKey, EMFAntennaReport>
    let measuredCells: ExpiringCache<MeasuredCellsQuery, [MeasuredCell]>
    let carrierSets: ExpiringCache<MeasuredCellsQuery, [CarrierSet]>
    let observedSites: ExpiringCache<Int, ObservedSiteRecord?>
    let sitesNearby: ExpiringCache<SitesNearby, [EstimatedSite]>
    private(set) var accountRevision = 0

    private static let recordLifetime: TimeInterval = 2 * 60
    private static let registerLifetime: TimeInterval = 5 * 60
    private static let antennaTableLifetime: TimeInterval = 24 * 60 * 60
    private static let measuredLifetime: TimeInterval = 5 * 60

    init(service: TowerbirdService, auth: AuthManager, catalog: Catalog) {
        locations = ExpiringCache(lifetime: Self.recordLifetime) { try await service.location($0, withSightings: catalog.observations != .off) }
        registerLocations = ExpiringCache(lifetime: Self.registerLifetime) { try await service.registerLocation($0) }
        stations = ExpiringCache(lifetime: Self.recordLifetime) { try await service.station($0, withSightings: catalog.observations != .off) }
        officialSites = ExpiringCache(lifetime: Self.recordLifetime) { try await service.officialSite($0) }
        antennaTables = ExpiringCache(lifetime: Self.antennaTableLifetime) { try await service.emfAntennaTable(for: $0.target, reportURL: $0.reportURL) }
        measuredCells = ExpiringCache(lifetime: Self.measuredLifetime) { try await service.measuredCells($0, usesSession: auth.holdsObservationScope) }
        carrierSets = ExpiringCache(lifetime: Self.measuredLifetime) { try await service.carrierSets($0, usesSession: auth.holdsObservationScope) }
        observedSites = ExpiringCache(lifetime: Self.measuredLifetime) { try await service.observedSite($0, usesSession: auth.holdsObservationScope) }
        sitesNearby = ExpiringCache(lifetime: Self.measuredLifetime) { try await service.observedSites(near: $0, includesMine: auth.holdsObservationScope) }
        auth.observeAccount { [weak self] _ in
            guard let self else { return }
            removeAll()
            measuredCells.startOver()
            carrierSets.startOver()
            observedSites.startOver()
            sitesNearby.startOver()
            accountRevision += 1
        }
    }

    func location(_ id: Int, containing stationID: Int) async throws -> Location {
        if let cached = locations.cachedValue(for: id), !cached.hasStation(stationID) { locations.remove(id) }
        return try await locations.value(for: id)
    }

    func store(_ site: OfficialSite) {
        officialSites.store(site, for: site.id)
    }

    func removeAll() {
        locations.removeAll()
        registerLocations.removeAll()
        stations.removeAll()
        officialSites.removeAll()
        antennaTables.removeAll()
        measuredCells.removeAll()
        carrierSets.removeAll()
        observedSites.removeAll()
        sitesNearby.removeAll()
    }
}
