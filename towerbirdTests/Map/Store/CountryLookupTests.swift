import Foundation
import MapKit
import Testing
@testable import towerbird

@MainActor
struct CountryLookupTests {
    private static let poland = #"{"code":"PL","capabilities":{"official":true},"defaultView":{"west":14.1,"south":49.0,"east":24.2,"north":54.9}}"#
    private static let germany = #"{"code":"DE","capabilities":{"official":false},"defaultView":{"west":5.8,"south":47.2,"east":15.1,"north":55.1}}"#

    @MainActor
    private final class AskedBoxes {
        var boxes: [BBox] = []
        var release: CheckedContinuation<Void, Never>?
    }

    private static func lookup(_ countries: [String], fetchCodes: @escaping @Sendable (BBox) async throws -> Set<String> = { _ in [] }) throws -> CountryLookup {
        let server = try Server.parse("\(UUID().uuidString.lowercased()).map-tests.invalid").get()
        let disk = DiskCache(server.storage, .catalog)
        defer { try? FileManager.default.removeItem(at: server.storage.folder(.catalog)) }
        let json = #"{"data":["# + countries.joined(separator: ",") + "]}"
        disk.write(Data(json.utf8), as: "countries")
        let service = TowerbirdService(api: APIClient(tokens: TokenStore(server: server), server: server))
        return CountryLookup(catalog: Catalog.signedOut(on: server, service: service), fetchCodes: fetchCodes)
    }

    private static func region(latitude: Double, longitude: Double) -> MKCoordinateRegion {
        MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), span: MKCoordinateSpan(latitudeDelta: 0.3, longitudeDelta: 0.5))
    }

    private static func answer(_ lookup: CountryLookup, for region: MKCoordinateRegion) async {
        await withCheckedContinuation { continuation in
            lookup.onAnswer = { continuation.resume() }
            lookup.lookUp(region)
        }
    }

    @Test func aViewFarFromEveryRegisterCountryNeedsNoAnswer() throws {
        let lookup = try Self.lookup([Self.poland, Self.germany])

        #expect(lookup.knowsRegisterCoverage(of: Self.region(latitude: 50.9, longitude: 7.0)))
    }

    @Test func aViewOverARegisterCountryWaitsForTheAnswer() throws {
        let lookup = try Self.lookup([Self.poland, Self.germany])

        #expect(!lookup.knowsRegisterCoverage(of: Self.region(latitude: 50.06, longitude: 19.94)))
        #expect(!lookup.knowsRegisterCoverage(of: Self.region(latitude: 51.0, longitude: 14.5)), "near the border")
        #expect(!lookup.knowsRegisterCoverage(of: nil))
    }

    @Test func aWidenedAnswerNamingANeighbourIsAskedAgainForTheView() async throws {
        let asked = AskedBoxes()
        let lookup = try Self.lookup([Self.poland, Self.germany]) { @MainActor box in
            asked.boxes.append(box)
            return asked.boxes.count == 1 ? ["DE", "PL"] : ["DE"]
        }
        let dresden = Self.region(latitude: 51.05, longitude: 13.74)

        await Self.answer(lookup, for: dresden)

        try #require(asked.boxes.count == 2)
        #expect(asked.boxes[0].contains(asked.boxes[1]), "the second ask is the tighter view box")
        #expect(lookup.countryCodes(in: dresden) == ["DE"])
        #expect(lookup.knowsRegisterCoverage(of: dresden))
    }

    @Test func aViewMovedWhileTheWidenedAskRunsIsTheOneAskedAgain() async throws {
        let asked = AskedBoxes()
        let lookup = try Self.lookup([Self.poland, Self.germany]) { @MainActor box in
            asked.boxes.append(box)
            guard asked.boxes.count == 1 else { return ["DE"] }
            await withCheckedContinuation { asked.release = $0 }
            return ["DE", "PL"]
        }
        let dresden = Self.region(latitude: 51.05, longitude: 13.74)
        let moved = Self.region(latitude: 51.05, longitude: 13.77)

        await withCheckedContinuation { continuation in
            lookup.onAnswer = { continuation.resume() }
            lookup.lookUp(dresden)
            Task { @MainActor in
                while asked.release == nil { try? await Task.sleep(for: .milliseconds(10)) }
                lookup.lookUp(moved)
                asked.release?.resume()
            }
        }

        try #require(asked.boxes.count == 2)
        #expect(asked.boxes[1].contains(BBox(region: moved)))
        #expect(!asked.boxes[1].contains(BBox(region: dresden)), "the second ask is the newer view box")
        #expect(lookup.countryCodes(in: moved) == ["DE"])
    }

    @Test func aWidenedAnswerWithOneCountryIsTakenAsIs() async throws {
        let asked = AskedBoxes()
        let lookup = try Self.lookup([Self.poland, Self.germany]) { @MainActor box in
            asked.boxes.append(box)
            return ["PL"]
        }
        let krakow = Self.region(latitude: 50.06, longitude: 19.94)

        await Self.answer(lookup, for: krakow)

        #expect(asked.boxes.count == 1)
        #expect(lookup.countryCodes(in: krakow) == ["PL"])
    }

    @Test func aSoleCountryIsAlwaysKnown() throws {
        let lookup = try Self.lookup([Self.poland])

        #expect(lookup.knowsRegisterCoverage(of: Self.region(latitude: 50.06, longitude: 19.94)))
        #expect(lookup.countries(in: Self.region(latitude: 50.06, longitude: 19.94)).map(\.code) == ["PL"])
    }
}
