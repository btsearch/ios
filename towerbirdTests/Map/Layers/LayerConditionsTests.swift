import Foundation
import Testing
@testable import towerbird

struct LayerConditionsTests {
    private static func country(_ code: String, links: Bool, plannedEMF: Bool) throws -> Country {
        let json = #"{"code":"\#(code)","capabilities":{"microwaveLinks":\#(links),"emf":\#(plannedEMF)}}"#
        return try JSONDecoder().decode(Country.self, from: Data(json.utf8))
    }

    @Test func nothingFadesWhileTheServerAndTheCountriesAreUnknown() {
        let conditions = LayerConditions()
        for layer in MapSheetLayer.allCases {
            #expect(conditions.isAvailable(layer), "\(layer)")
        }
    }

    @Test func measurementsTurnedOffTakeOnlyTheirOwnLayers() {
        let conditions = LayerConditions(switchedOn: [.trails], observations: .off)
        #expect(MapSheetLayer.allCases.filter { !conditions.isAvailable($0) } == [.trails, .estimatedStations])
        #expect(conditions.canSwitch(.trails), "it can still be turned off")
        #expect(!conditions.canSwitch(.estimatedStations))
    }

    @Test func aLayerNeedsOneCountryThatHasIt() throws {
        let without = try Self.country("CZ", links: false, plannedEMF: false)
        var conditions = LayerConditions(countries: [without])
        #expect(!conditions.isAvailable(.microwaveLinks))
        #expect(!conditions.isAvailable(.plannedEMF))
        #expect(conditions.isAvailable(.azimuths))

        conditions.countries.append(try Self.country("PL", links: true, plannedEMF: false))
        #expect(conditions.isAvailable(.microwaveLinks))
        #expect(!conditions.isAvailable(.plannedEMF))
    }

    @Test func theZoomNoteNamesOnlyLayersThatACloserZoomWouldShow() throws {
        let everything = Set(MapSheetLayer.allCases)
        var conditions = LayerConditions(switchedOn: [.azimuths, .microwaveLinks, .trails], zoomedOut: everything, observations: .on)
        func named() -> [MapSheetLayer] { MapSheetLayer.allCases.filter(conditions.asksToZoomIn) }
        #expect(named() == [.azimuths, .microwaveLinks, .trails])

        conditions.privateCountries = PrivateCountries.some
        #expect(named().contains(.trails))
        conditions.privateCountries = .all
        #expect(named() == [.azimuths, .microwaveLinks])

        conditions.countries = [try Self.country("CZ", links: false, plannedEMF: false)]
        #expect(named() == [.azimuths])

        conditions.zoomedOut = []
        #expect(named().isEmpty)
    }
}
