import Foundation
import Testing
@testable import towerbird

@MainActor
struct ShownSightingsTests {
    private static func shown(in countryCode: String, observations: Bool?, sightings: String = #"{"firstSeenOn":"2026-03-03","lastSeenOn":"2026-12-14"}"#) async throws -> Sightings? {
        let server = try Server.parse("shown-sightings-\(UUID().uuidString.lowercased()).invalid").get()
        let configuration = StubURLProtocol.configuration(for: server) { request, _ in
            switch request.url?.lastPathComponent {
            case "settings": observations.map { (200, #"{"data":{"isMaintenanceMode":false,"features":{"observations":\#($0)}}}"#) } ?? (500, "{}")
            case "countries": (200, #"{"data":[{"code":"PL"},{"code":"DE","features":{"observationsPublic":false}}]}"#)
            default: (200, #"{"data":[]}"#)
            }
        }
        let api = APIClient(tokens: TokenStore(server: server, stored: nil), server: server, configuration: configuration)
        let catalog = Catalog.signedOut(on: server, service: TowerbirdService(api: api))
        await catalog.load()
        try? FileManager.default.removeItem(at: server.storage.folder(.catalog))
        let station = try decoded(Station.self, """
        {"id":7,"status":"active","isConfirmed":true,"sightings":\(sightings),
         "location":{"id":1,"countryCode":"\(countryCode)","latitude":50,"longitude":19}}
        """)
        return catalog.shownSightings(of: station)
    }

    @Test
    func aStationsMeasurementsShowOnlyWhereTheServerAndTheCountryShareThem() async throws {
        #expect(try await Self.shown(in: "PL", observations: true)?.lastSeenOn == "2026-12-14")
        #expect(try await Self.shown(in: "PL", observations: true, sightings: "null") == nil)
        #expect(try await Self.shown(in: "DE", observations: true) == nil)
        #expect(try await Self.shown(in: "PL", observations: false) == nil)
        #expect(try await Self.shown(in: "PL", observations: nil) == nil)
    }
}
