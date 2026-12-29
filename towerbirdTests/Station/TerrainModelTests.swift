import Foundation
import Testing
@testable import towerbird

@MainActor
struct TerrainModelTests {
    @Test func aPollThatFailsReplacesThePartialResultWithTheError() async throws {
        let accounts = try SwitchingAccounts("terrain-poll-tests.invalid") { request, _ in
            guard request.httpMethod == "POST" else { return (500, "{}") }
            return (200, #"""
            {"data":{"id":"p1","status":"ready","result":{
              "terrainVerdict":"clear","surfaceVerdict":"pending","distanceMeters":1200,"bearing":45,
              "pathLossDb":100,"referenceFieldStrengthDbuvm":60,"samples":[]
            }}}
            """#)
        }
        let model = TerrainModel(target: .database(7))
        let request = TerrainModel.Request(latitude: 52, longitude: 21, height: 1.5, antennaKey: nil, attempt: 0)

        let calculating = Task { await model.calculate(request, service: accounts.service) }
        try await waitUntil { model.current(for: request)?.profile?.result != nil }
        await calculating.value

        let calculation = try #require(model.current(for: request))
        #expect(calculation.profile == nil)
        #expect(calculation.errorMessage != nil)
        #expect(!calculation.isAbandoned)
    }
}
