import CoreLocation
import Foundation

private struct WatchState: Decodable, Sendable { let isWatched: Bool }

struct TowerbirdService: Sendable {
    let api: APIClient

    static let stationInclude = "operator,location.region,cells.band,sectors,backhaul"
    static let locationInclude = "region,stations,stations.operator,stations.cells,stations.sectors,stations.backhaul"
    static let officialSiteInclude = "location,location.region,permits,permits.sectors"
    static let allStatuses = StationStatus.filterable.map(\.rawValue).joined(separator: ",")

    enum PageLimit {
        static let searchResults = 15
        static let siteIDCandidates = 200
        static let userComments = 20
        static let userPhotos = 15
        static let licensees = 1000
        static let licenseeTotal = 10_000
        static let licenseeFilter = 100
        static let permits = 200
        static let microwaveLinkSearch = 100
        static let registerSites = 20
        static let notifications = 50
        static let lists = 200
        static let listStations = 200
        static let listRegisterSites = 1000
    }

    func settings() async throws -> SiteSettings { try await api.data(Endpoint(.get, "/settings")) }
    func countriesData() async throws -> Data { try await api.raw(Endpoint(.get, "/countries")) }
    func operatorsData() async throws -> Data {
        try await api.raw(Endpoint(.get, "/operators", query: [URLQueryItem(name: "include", value: "conventions")]))
    }
    func bandsData() async throws -> Data { try await api.raw(Endpoint(.get, "/bands")) }
    func regionsData() async throws -> Data { try await api.raw(Endpoint(.get, "/regions")) }
    func brandsData() async throws -> Data { try await api.raw(Endpoint(.get, "/brands")) }

    func bandPlan(countryCode: String) async throws -> [BandPlanEntry] {
        try await api.page(Endpoint(.get, "/countries/\(countryCode)/bands"), as: BandPlanEntry.self).data
    }

    func structureOwners(countryCode: String) async throws -> [StructureOwner] {
        let query = [URLQueryItem(name: "countryCodes", value: countryCode)]
        return try await api.page(Endpoint(.get, "/structure-owners", query: query), as: StructureOwner.self).data
    }

    func regions(in bbox: BBox) async throws -> [Region] {
        try await api.page(Endpoint(.get, "/regions", query: [URLQueryItem(name: "bbox", value: bbox.query)], wait: .failFast), as: Region.self).data
    }

    func region(at coordinate: CLLocationCoordinate2D) async throws -> Region? {
        var query: [URLQueryItem] = []
        query.add(coordinate)
        return try await api.page(Endpoint(.get, "/regions", query: query), as: Region.self).data.first
    }

    func allPages<T: Decodable & Sendable>(_ path: String, query: [URLQueryItem], auth: Endpoint.Auth = .optional, cap: Int = .max) async throws -> [T] {
        var items: [T] = []
        var cursor: String?
        repeat {
            var pageQuery = query
            pageQuery.add("cursor", cursor)
            let page = try await api.page(Endpoint(.get, path, query: pageQuery, auth: auth), as: T.self)
            items += page.data
            let next = page.paging?.nextCursor
            if next == cursor { break }
            cursor = next
        } while cursor != nil && items.count < cap
        return items
    }

    static func searchQueryItem(_ text: String) -> URLQueryItem {
        URLQueryItem(name: "q", value: text.apiSearchText)
    }

    func location(_ id: Int, withSightings: Bool = false) async throws -> Location {
        try await Self.askingForSightings(withSightings) { withSightings in
            var query: [URLQueryItem] = []
            query.add("include", Self.locationInclude + (withSightings ? ",stations.sightings,stations.cells.sightings" : ""))
            query.add("statuses", Self.allStatuses)
            return try await api.data(Endpoint(.get, "/locations/\(id)", query: query))
        }
    }

    func station(_ id: Int, withSightings: Bool = false) async throws -> Station {
        try await Self.askingForSightings(withSightings) { withSightings in
            let include = Self.stationInclude + (withSightings ? ",sightings,cells.sightings" : "")
            return try await api.data(Endpoint(.get, "/stations/\(id)", query: [URLQueryItem(name: "include", value: include)]))
        }
    }

    // Servers without measurements refuse the whole request if it asks for sightings
    private static func askingForSightings<Answer>(_ wanted: Bool, _ ask: (_ withSightings: Bool) async throws -> Answer) async throws -> Answer {
        guard wanted else { return try await ask(false) }
        do {
            return try await ask(true)
        } catch APIError.http(status: 400, code: _, message: _) {
            return try await ask(false)
        }
    }

    func siblings(stationID: Int) async throws -> [Station] {
        try await api.page(Endpoint(.get, "/stations/\(stationID)/siblings", query: [URLQueryItem(name: "include", value: "sectors")]), as: Station.self).data
    }

    func photos(stationID: Int) async throws -> [Photo] {
        try await api.page(Endpoint(.get, "/stations/\(stationID)/photos"), as: Photo.self).data
    }

    func photos(locationID: Int) async throws -> [Photo] {
        let query = [URLQueryItem(name: "include", value: "selections.station")]
        return try await api.page(Endpoint(.get, "/locations/\(locationID)/photos", query: query), as: Photo.self).data
    }

    func comments(stationID: Int) async throws -> [Comment] {
        try await api.page(Endpoint(.get, "/stations/\(stationID)/comments", auth: .optionalButNeverDowngraded), as: Comment.self).data
    }

    // The server only takes file parts typed `image/*`
    func postComment(stationID: Int, content: String, jpegPhotos: [Data], idempotencyKey: String) async throws -> Comment {
        var form = MultipartForm()
        form.add("content", value: content)
        for (index, photo) in jpegPhotos.enumerated() {
            form.add("files", file: photo, filename: "photo-\(index + 1).jpg", type: "image/jpeg")
        }
        let body = form.finish()
        return try await api.data(Endpoint(.post, "/stations/\(stationID)/comments", body: body, contentType: form.contentType, idempotency: .key(idempotencyKey), wait: .upload))
    }

    func search(_ text: String) async throws -> Page<Station> {
        let query = [
            Self.searchQueryItem(text),
            URLQueryItem(name: "statuses", value: Self.allStatuses),
            URLQueryItem(name: "include", value: "operator,location.region,cells.band"),
            URLQueryItem(name: "limit", value: String(PageLimit.searchResults)),
            URLQueryItem(name: "includeTotal", value: "true")
        ]
        return try await api.page(Endpoint(.get, "/search", query: query), as: Station.self)
    }

    // The server matches loosely, so only an exact ID counts
    func stationWithSiteID(_ siteID: String, operatorID: Int) async throws -> Station? {
        let query = [
            URLQueryItem(name: "q", value: "bts_id:\"\(siteID)\""),
            URLQueryItem(name: "operatorIds", value: String(operatorID)),
            URLQueryItem(name: "statuses", value: Self.allStatuses),
            URLQueryItem(name: "limit", value: String(PageLimit.siteIDCandidates))
        ]
        let page = try await api.page(Endpoint(.get, "/search", query: query), as: Station.self)
        let wanted = siteID.lowercased()
        return page.data.first { $0.operatorId == operatorID && $0.siteId?.trimmingCharacters(in: .whitespaces).lowercased() == wanted }
    }

    func userProfile(_ username: String) async throws -> UserProfile {
        try await api.data(Endpoint(.get, "/users/\(username.urlPathSegment)", auth: .optionalButNeverDowngraded))
    }

    func userComments(_ username: String, operatorID: Int? = nil, cursor: String? = nil) async throws -> Page<Comment> {
        var query = [
            URLQueryItem(name: "include", value: "station.location"),
            URLQueryItem(name: "sort", value: "-createdAt"),
            URLQueryItem(name: "limit", value: String(PageLimit.userComments))
        ]
        query.add("operatorIds", operatorID.map(String.init))
        query.add("cursor", cursor)
        if cursor == nil { query.add("includeTotal", "true") }
        return try await api.page(Endpoint(.get, "/users/\(username.urlPathSegment)/comments", query: query, auth: .optionalButNeverDowngraded), as: Comment.self)
    }

    func userPhotos(_ username: String) async throws -> [Photo] {
        let query = [URLQueryItem(name: "include", value: "location,selections.station"), URLQueryItem(name: "limit", value: String(PageLimit.userPhotos))]
        return try await api.page(Endpoint(.get, "/users/\(username.urlPathSegment)/photos", query: query, auth: .optionalButNeverDowngraded), as: Photo.self).data
    }

    func isWatching(_ target: StationTarget) async throws -> Bool {
        try await api.data(Endpoint(.get, target.watchPath, auth: .required), as: WatchState.self).isWatched
    }

    func setWatching(_ watching: Bool, for target: StationTarget) async throws {
        try await api.send(Endpoint(watching ? .put : .delete, target.watchPath))
    }
}

private extension StationTarget {
    var watchPath: String {
        switch self {
        case let .database(id): "/stations/\(id)/watch"
        case let .register(id): "/official/sites/\(id)/watch"
        case .estimated: preconditionFailure("An estimated station can't be watched")
        }
    }
}
