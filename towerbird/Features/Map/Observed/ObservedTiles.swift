import Foundation

enum ObservedTiles {
    static let trails = "observed/trails/"
    static let ownTrails = "observed/trails/mine/"
    static let coverage = "observed/coverage/"
    static let ownCoverage = "observed/coverage/mine/"

    static let ownPaths = [ownTrails, ownCoverage]
    private static let coverageCellLimit = 48

    static func tileJSON(_ path: String, api: URL, query: [URLQueryItem]) -> URL {
        api.appending(path: path + "tilejson").appending(queryItems: query)
    }

    static func coverageTileJSON(cellIDs: some Sequence<Int>, isMine: Bool, api: URL) -> URL? {
        let ids = Set(cellIDs).sorted().prefix(coverageCellLimit)
        guard !ids.isEmpty else { return nil }
        let query = [URLQueryItem(name: "observedCellIds", value: ids.map(String.init).joined(separator: ","))]
        return tileJSON(isMine ? ownCoverage : coverage, api: api, query: query)
    }

    static func isObserved(_ url: URL) -> Bool {
        contains(url, trails) || contains(url, coverage)
    }

    static func isOwn(_ url: URL) -> Bool {
        ownPaths.contains { contains(url, $0) }
    }

    static func contains(_ url: URL, _ path: String) -> Bool {
        url.path().contains("/" + path)
    }
}

extension MapTileFailure {
    var ownTileRefusal: OwnTileRefusal? {
        guard ObservedTiles.isOwn(url) else { return nil }
        switch status {
        case 401: return OwnTileRefusal(.unauthorized, url: url, sentAuthorization: sentAuthorization)
        case 403: return OwnTileRefusal(.forbidden, url: url, sentAuthorization: sentAuthorization)
        default: return nil
        }
    }

    var trailsSourceKey: String? {
        if ownTileRefusal?.status == .unauthorized { return nil }
        return TrailsLayer.failedSourceKey(of: url)
    }
}
