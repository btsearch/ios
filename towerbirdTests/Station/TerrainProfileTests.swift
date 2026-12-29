import Foundation
import Testing
@testable import towerbird

struct TerrainProfileTests {
    private func profile(status: String = "ready", surface: String? = "clear", bearing: Double = 45, failure: Bool = false) throws -> TerrainProfile {
        var json: [String: Any] = ["id": "p1", "status": status]
        if let surface {
            json["result"] = [
                "terrainVerdict": "clear", "surfaceVerdict": surface, "distanceMeters": 1200, "bearing": bearing,
                "pathLossDb": 100, "referenceFieldStrengthDbuvm": 60, "samples": [[String: Any]](),
            ]
        }
        if failure { json["failure"] = ["reason": "antennaNotFound"] }
        return try JSONDecoder().decode(TerrainProfile.self, from: JSONSerialization.data(withJSONObject: json))
    }

    @Test func aBearingJustUnderNorthReadsAsZero() throws {
        #expect(try profile(bearing: 359.6).result?.bearingDegrees == 0)
        #expect(try profile(bearing: 359.4).result?.bearingDegrees == 359)
        #expect(try profile(bearing: 0.4).result?.bearingDegrees == 0)
    }

    @Test func aProfileWithoutAFailureOrAFinishedResultHasNoOutcome() throws {
        #expect(try profile(surface: "pending").hasNoOutcome)
        #expect(try profile(status: "pending", surface: nil).hasNoOutcome)
        #expect(try !profile(surface: "clear").hasNoOutcome)
        #expect(try !profile(status: "failed", surface: nil, failure: true).hasNoOutcome)
    }
}
