import Foundation

extension TowerbirdService {
    static let maxMicrowaveLinks = 1000

    func microwaveLinks(bbox: BBox, licenseeIDs: Set<Int>, createdAfter: String?, limit: Int, listID: String? = nil) async throws -> Page<MicrowaveLink> {
        var query: [URLQueryItem] = []
        query.add("bbox", bbox.query)
        query.add("listId", listID)
        query.add("licenseeIds", list: Array(licenseeIDs.sorted().prefix(PageLimit.licenseeFilter)))
        query.add("createdAfter", createdAfter)
        query.add("include", "licensee")
        query.add("limit", String(min(limit, Self.maxMicrowaveLinks)))
        query.add("includeTotal", "true")
        return try await api.page(Endpoint(.get, "/official/microwave-links", query: query, wait: .failFast), as: MicrowaveLink.self)
    }

    func microwaveLinkLicensees() async throws -> [Licensee] {
        let query = [URLQueryItem(name: "hasMicrowaveLinks", value: "true"), URLQueryItem(name: "limit", value: String(PageLimit.licensees))]
        return try await allPages("/official/licensees", query: query, cap: PageLimit.licenseeTotal)
    }

    func officialSources() async throws -> [OfficialSource] {
        try await api.data(Endpoint(.get, "/official/sources"))
    }

    func officialBandLabels() async throws -> [OfficialBandLabel] {
        try await api.data(Endpoint(.get, "/official/band-labels"))
    }

    func officialPermits(siteID: String, operatorID: Int, sourceKey: String) async throws -> [Permit] {
        let query = [
            URLQueryItem(name: "siteIds", value: siteID),
            URLQueryItem(name: "operatorIds", value: String(operatorID)),
            URLQueryItem(name: "sourceKeys", value: sourceKey),
            URLQueryItem(name: "include", value: "sectors"),
            URLQueryItem(name: "limit", value: String(PageLimit.permits))
        ]
        return try await allPages("/official/permits", query: query)
    }

    func microwaveLink(_ id: Int) async throws -> MicrowaveLink {
        try await api.data(Endpoint(.get, "/official/microwave-links/\(id)", query: [URLQueryItem(name: "include", value: "licensee")]))
    }

    func microwaveLinkGroup(containing id: Int) async throws -> [MicrowaveLink] {
        let seed = try await microwaveLink(id)
        var query: [URLQueryItem] = []
        if let number = seed.permit.number, !number.isEmpty {
            query.add("permitNumbers", number)
        } else {
            let margin = 0.0005
            let box = BBox(
                west: min(seed.tx.longitude, seed.rx.longitude) - margin,
                south: min(seed.tx.latitude, seed.rx.latitude) - margin,
                east: max(seed.tx.longitude, seed.rx.longitude) + margin,
                north: max(seed.tx.latitude, seed.rx.latitude) + margin
            )
            query.add("bbox", box.query)
        }
        query.add("licenseeIds", seed.licenseeId.map(String.init))
        query.add("include", "licensee")
        query.add("limit", String(Self.maxMicrowaveLinks))
        let siblings = try await api.page(Endpoint(.get, "/official/microwave-links", query: query), as: MicrowaveLink.self).data
        return siblings.contains { $0.id == seed.id } ? siblings : [seed] + siblings
    }

    // `q` matches permit numbers only
    func searchMicrowaveLinks(_ text: String) async throws -> [MicrowaveLink] {
        let query = [
            Self.searchQueryItem(text),
            URLQueryItem(name: "include", value: "licensee"),
            URLQueryItem(name: "limit", value: String(PageLimit.microwaveLinkSearch))
        ]
        return try await api.page(Endpoint(.get, "/official/microwave-links", query: query), as: MicrowaveLink.self).data
    }

    func registerLocation(_ id: Int) async throws -> OfficialLocation {
        try await api.data(Endpoint(.get, "/official/locations/\(id)", query: [URLQueryItem(name: "include", value: "region,sites,sites.permits,sites.permits.sectors")]))
    }

    func officialSite(_ id: Int) async throws -> OfficialSite {
        try await api.data(Endpoint(.get, "/official/sites/\(id)", query: [URLQueryItem(name: "include", value: Self.officialSiteInclude)]))
    }

    func searchRegister(_ text: String) async throws -> [OfficialSite] {
        let query = [
            Self.searchQueryItem(text),
            URLQueryItem(name: "include", value: "location,permits"),
            URLQueryItem(name: "limit", value: String(PageLimit.registerSites))
        ]
        return try await api.page(Endpoint(.get, "/official/sites", query: query), as: OfficialSite.self).data
    }

    func linkedOfficialSites(stationID: Int) async throws -> [OfficialSite] {
        let query = [
            URLQueryItem(name: "stationIds", value: String(stationID)),
            URLQueryItem(name: "include", value: Self.officialSiteInclude),
            URLQueryItem(name: "limit", value: String(PageLimit.registerSites))
        ]
        return try await api.page(Endpoint(.get, "/official/sites", query: query), as: OfficialSite.self).data
    }
}
