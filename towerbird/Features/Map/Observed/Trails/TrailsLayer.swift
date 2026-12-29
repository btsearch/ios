import Foundation

struct TrailBands: Equatable, Sendable {
    let bandIDs: [Int]
    let includesUnknown: Bool
}

struct TrailsLayer: VectorTileLayer {
    static let minZoom = 6.0

    let tileJSON: URL
    var isMine = false
    let rats: [Rat]
    let bands: TrailBands?
    var attempt = 0

    var sourceKey: String? { Self.sourceKey(of: tileJSON) }

    static func failedSourceKey(of url: URL) -> String? {
        guard ObservedTiles.contains(url, ObservedTiles.trails) else { return nil }
        return sourceKey(of: url)
    }

    private static func sourceKey(of url: URL) -> String? {
        guard let ids = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first(where: { $0.name == "operatorIds" })?.value else { return nil }
        return ObservedTiles.contains(url, ObservedTiles.ownTrails) ? "mine:" + ids : ids
    }
}

extension TrailsLayer {
    static func drawn(_ pick: TrailsPick?, api: URL, attempt: Int, ownTilesReady: Bool, ownReloads: Int) -> TrailsLayer? {
        guard let pick, let legend = pick.content.legend, !legend.isPrivate else { return nil }
        guard !legend.isMine || ownTilesReady else { return nil }
        return TrailsLayer(legend: legend, bands: pick.bands, api: api, attempt: legend.isMine ? attempt + ownReloads : attempt)
    }

    init(legend: TrailsLegend, bands: TrailBands?, api: URL, attempt: Int) {
        self.init(
            tileJSON: ObservedTiles.tileJSON(
                legend.isMine ? ObservedTiles.ownTrails : ObservedTiles.trails,
                api: api,
                query: [URLQueryItem(name: "operatorIds", value: String(legend.shown.id))]
            ),
            isMine: legend.isMine,
            rats: legend.rats,
            bands: legend.isMine ? nil : bands,
            attempt: attempt
        )
    }
}
