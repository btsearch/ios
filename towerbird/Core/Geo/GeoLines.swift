import Foundation

struct GeoPosition: Decodable, Hashable, Sendable, Positioned {
    let latitude: Double
    let longitude: Double

    init(from decoder: Decoder) throws {
        var pair = try decoder.unkeyedContainer()
        longitude = try pair.decode(Double.self)
        latitude = try pair.decode(Double.self)
    }
}

struct GeoLines: Decodable, Hashable, Sendable {
    let coordinates: [[GeoPosition]]
}
