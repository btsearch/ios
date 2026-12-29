import Foundation
import Testing
@testable import towerbird

struct TerrainAntennaTitleTests {
    private static func antenna(azimuth: Double?) throws -> TerrainAntenna {
        var json: [String: Any] = ["key": "a", "technology": "lte", "labelMhz": 800]
        if let azimuth { json["azimuth"] = azimuth }
        return try JSONDecoder().decode(TerrainAntenna.self, from: JSONSerialization.data(withJSONObject: json))
    }

    @Test func theDirectionReadsLikeEveryOtherAzimuth() throws {
        #expect(try Self.antenna(azimuth: 120).title.hasSuffix(", \(Azimuth.degrees(120).shortTitle)"))
        #expect(try Self.antenna(azimuth: 360).title.hasSuffix(", \(Azimuth.omni.shortTitle)"))
        #expect(try Self.antenna(azimuth: nil).title == "4G 800")
    }
}
