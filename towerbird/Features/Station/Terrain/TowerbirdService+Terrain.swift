import CoreLocation
import Foundation

extension TowerbirdService {
    func createTerrainProfile(for target: StationTarget, receiver: CLLocationCoordinate2D, heightMeters: Double, antennaKey: String?) async throws -> (value: TerrainProfile, retryAfter: TimeInterval?) {
        let body = TerrainProfileBody(
            stationId: target.stationID,
            officialSiteId: target.officialSiteID,
            receiver: TerrainProfileBody.Receiver(latitude: receiver.latitude, longitude: receiver.longitude, heightMeters: heightMeters),
            antennaKey: antennaKey
        )
        let endpoint = try Endpoint.json(.post, "/terrain-profiles", query: [URLQueryItem(name: "include", value: "candidates")], body: body, auth: .optional, idempotency: .withoutKey)
        return try await api.polled(endpoint)
    }

    func terrainProfile(_ id: String) async throws -> (value: TerrainProfile, retryAfter: TimeInterval?) {
        try await api.polled(Endpoint(.get, "/terrain-profiles/\(id)", query: [URLQueryItem(name: "include", value: "candidates")]))
    }
}

private struct TerrainProfileBody: Encodable, Sendable {
    struct Receiver: Encodable, Sendable {
        let latitude: Double
        let longitude: Double
        let heightMeters: Double
    }

    let stationId: Int?
    let officialSiteId: Int?
    let receiver: Receiver
    let antennaKey: String?
}
