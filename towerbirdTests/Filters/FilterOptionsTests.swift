import Foundation
import Testing
@testable import towerbird

@MainActor
struct FilterOptionsTests {
    private static let orange = 1
    private static let play = 2
    private static let networks = 3
    private static let telekom = 10

    private static let countries = #"""
    {"data":[
        {"code":"PL","isVisible":true,"contributions":"open","capabilities":{"official":true,"microwaveLinks":true,"emf":true}},
        {"code":"DE","isVisible":true,"contributions":"open","capabilities":{"official":false,"microwaveLinks":false,"emf":false}}
    ]}
    """#

    private static let operators = #"""
    {"data":[
        {"id":1,"countryCode":"PL","name":"Orange","sortPriority":1,"links":[]},
        {"id":2,"countryCode":"PL","name":"Play","sortPriority":2,"links":[]},
        {"id":3,"countryCode":"PL","name":"NetWorks","links":[]},
        {"id":10,"countryCode":"DE","name":"Telekom","sortPriority":1,"links":[]}
    ]}
    """#

    private static func catalog() throws -> Catalog {
        let server = try Server.parse("\(UUID().uuidString.lowercased()).map-tests.invalid").get()
        let disk = DiskCache(server.storage, .catalog)
        defer { try? FileManager.default.removeItem(at: server.storage.folder(.catalog)) }
        disk.write(Data(countries.utf8), as: "countries")
        disk.write(Data(operators.utf8), as: "operators")
        return Catalog.signedOut(on: server)
    }

    private static func options(_ catalog: Catalog, onMap: [String], source: MapFilters.Source = .database, operatorIDs: Set<Int> = [], countryCodes: Set<String> = [], bandLabels: Set<Int> = [], registerBandLabels: [OfficialBandLabel]? = nil) -> FilterOptions {
        var filters = MapFilters()
        filters.source = source
        filters.operatorIDs = operatorIDs
        filters.countryCodes = countryCodes
        filters.bandLabels = bandLabels
        return FilterOptions(catalog: catalog, countriesOnMap: onMap, filters: filters, source: source, registerBandLabels: registerBandLabels)
    }

    @Test func operatorsArePerCountryWithMainTilesAndTickedOffScreenOnes() throws {
        let options = Self.options(try Self.catalog(), onMap: ["PL"], operatorIDs: [Self.telekom])

        let groups = options.operatorGroups

        #expect(groups.map(\.countryCode) == ["PL", "DE"])
        let poland = try #require(groups.first)
        #expect(poland.inline.map(\.id) == [Self.orange, Self.play])
        #expect(poland.more.map(\.id) == [Self.networks])
        #expect(!poland.isOffScreen)
        let germany = try #require(groups.last)
        #expect(germany.isOffScreen)
        #expect(germany.inline.map(\.id) == [Self.telekom])
        #expect(!options.showsCountryFacet)
    }

    @Test func theRegisterOffersOnlyOperatorsOfRegisterCountries() throws {
        let options = Self.options(try Self.catalog(), onMap: ["PL", "DE"], source: .register, operatorIDs: [Self.telekom])

        #expect(options.operatorGroups.map(\.countryCode) == ["PL"])
    }

    @Test func registerBandsComeFromTheCountriesInViewAndPickedOnesStay() throws {
        let labels = [
            OfficialBandLabel(countryCode: "PL", labelMhz: 1800),
            OfficialBandLabel(countryCode: "PL", labelMhz: 800),
            OfficialBandLabel(countryCode: "PL", labelMhz: 3500),
            OfficialBandLabel(countryCode: "PL", labelMhz: nil),
            OfficialBandLabel(countryCode: "PL", labelMhz: 0),
            OfficialBandLabel(countryCode: "DE", labelMhz: 2600),
        ]

        let options = Self.options(try Self.catalog(), onMap: ["PL"], source: .register, bandLabels: [MapFilters.unknownBand, 700], registerBandLabels: labels)

        #expect(options.bandLabels == [700, 800, 1800, 3500])
    }

    @Test func aCountryPickedOffScreenStaysInTheFacet() throws {
        let options = Self.options(try Self.catalog(), onMap: ["PL", "DE"], countryCodes: ["CZ"])

        #expect(options.showsCountryFacet)
        #expect(options.countryFacet == ["PL", "DE", "CZ"])
        #expect(options.countries == ["CZ"])
    }

    @Test func withNothingOnTheMapEveryKnownCountryIsOffered() throws {
        let options = Self.options(try Self.catalog(), onMap: [])

        #expect(options.countries == ["PL", "DE"])
        #expect(!options.showsCountryFacet)
    }
}
