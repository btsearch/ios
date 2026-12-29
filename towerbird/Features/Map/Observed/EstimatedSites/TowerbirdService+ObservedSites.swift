import CoreLocation
import Foundation

struct EstimatedSitesPage: Sendable {
    let sites: [EstimatedSite]
    let returned: Int
    let total: Int?
}

struct SitesNearby: Hashable, Sendable {
    let bbox: BBox
    let operatorID: Int?

    init(around center: CLLocationCoordinate2D, meters: Double, operatorID: Int? = nil) {
        let latitudeMargin = meters / 2 / Geodesy.metersPerDegree
        let longitudeMargin = latitudeMargin / max(cos(center.latitude * .pi / 180), 0.01)
        bbox = BBox(
            west: center.longitude - longitudeMargin,
            south: center.latitude - latitudeMargin,
            east: center.longitude + longitudeMargin,
            north: center.latitude + latitudeMargin
        )
        self.operatorID = operatorID
    }
}

extension TowerbirdService {
    static let observedSitesLimit = 200
    private static let nearbySitesCap = 2000
    private static let observedSiteStatuses = "unmatched,suggested"

    func observedSites(bbox: BBox) async throws -> EstimatedSitesPage {
        try await observedSitesPage(Endpoint(.get, "/observed/sites", query: Self.observedSitesQuery(bbox), auth: .guest, wait: .failFast), isMine: false)
    }

    func myObservedSites(bbox: BBox) async throws -> EstimatedSitesPage {
        try await observedSitesPage(Endpoint(.get, "/observed/sites/mine", query: Self.observedSitesQuery(bbox), auth: .required, wait: .failFast), isMine: true)
    }

    // The server answers guests, but refuses a session without the observation scope
    func observedSite(_ id: Int, usesSession: Bool) async throws -> ObservedSiteRecord? {
        let query = [URLQueryItem(name: "include", value: "cells")]
        do {
            return try await api.data(Endpoint(.get, "/observed/sites/\(id)", query: query, auth: usesSession ? .optional : .guest), as: ObservedSiteRecord.self)
        } catch APIError.http(status: 404, code: _, message: _) {
            return nil
        }
    }

    func observedSites(near wanted: SitesNearby, includesMine: Bool) async throws -> [EstimatedSite] {
        let query = Self.observedSitesQuery(wanted.bbox, operatorID: wanted.operatorID)
        async let everyone = nearbySites("/observed/sites", query: query, isMine: false)
        var mine: [EstimatedSite]?
        if includesMine { mine = try? await nearbySites("/observed/sites/mine", query: query, isMine: true) }
        return EstimatedSite.merged(mine: mine ?? [], everyone: try await everyone)
    }

    private func nearbySites(_ path: String, query: [URLQueryItem], isMine: Bool) async throws -> [EstimatedSite] {
        let records: [ObservedSiteRecord] = try await allPages(path, query: query, auth: isMine ? .required : .guest, cap: Self.nearbySitesCap)
        return records.compactMap { $0.site(isMine: isMine) }
    }

    private func observedSitesPage(_ endpoint: Endpoint, isMine: Bool) async throws -> EstimatedSitesPage {
        let page = try await api.page(endpoint, as: ObservedSiteRecord.self)
        return EstimatedSitesPage(sites: page.data.compactMap { $0.site(isMine: isMine) }, returned: page.data.count, total: page.paging?.total)
    }

    private static func observedSitesQuery(_ bbox: BBox, operatorID: Int? = nil) -> [URLQueryItem] {
        var query: [URLQueryItem] = []
        query.add("bbox", bbox.query)
        query.add("operatorIds", operatorID.map(String.init))
        query.add("statuses", observedSiteStatuses)
        query.add("include", "cells")
        query.add("limit", String(observedSitesLimit))
        query.add("includeTotal", "true")
        return query
    }
}
