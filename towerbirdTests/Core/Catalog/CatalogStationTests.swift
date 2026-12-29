import Foundation
import Testing
@testable import towerbird

@MainActor
struct CatalogStationTests {
    private static let orange = #"{"id":6,"countryCode":"PL","brandId":3,"name":"Orange","shortCode":"OPL","sortPriority":3,"primaryPlmn":"26003","links":[{"kind":"jvMember","operatorId":8}]}"#
    private static let poland = #"{"code":"PL","isVisible":true,"contributions":"open","conventions":{"defaultGnbidLength":24,"sharedAreaCode":{"umts":true,"lte":true,"nr":true},"identifierPrefixes":{"networksId":"N!"}}}"#
    private static let czechia = #"{"code":"CZ","isVisible":true,"contributions":"open","conventions":{"defaultGnbidLength":24,"sharedAreaCode":{"umts":true,"lte":true,"nr":true},"identifierPrefixes":{"networksId":"CZ!"}}}"#

    private func station(operatorJSON: String?, location: String?) throws -> Station {
        let operatorPart = operatorJSON.map { #","operator":\#($0)"# } ?? ""
        let locationPart = location.map { #","location":\#($0)"# } ?? ""
        return try decoded(Station.self, #"{"id":1,"siteId":"1862","operatorId":6,"status":"active","isConfirmed":true,"identifiers":[{"kind":"networksId","value":"32008"}]\#(operatorPart)\#(locationPart)}"#)
    }

    @Test func aStationsCountryIsItsLocationsFirstThenItsOperators() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.orange)]"])
        let empty = try makeCatalog([:])
        let slovak = Self.orange.replacingOccurrences(of: #""PL""#, with: #""SK""#)
        let abroad = #"{"id":1,"countryCode":"CZ","city":"Katowice","latitude":50,"longitude":19,"region":{"id":7,"countryCode":"DE","name":"Bayern"}}"#

        #expect(catalog.countryCode(of: try station(operatorJSON: slovak, location: abroad)) == "CZ")
        #expect(catalog.countryCode(of: try station(operatorJSON: slovak, location: nil)) == "PL")
        #expect(empty.countryCode(of: try station(operatorJSON: slovak, location: nil)) == "SK")
        #expect(empty.countryCode(of: try station(operatorJSON: nil, location: nil)) == nil)
    }

    @Test func aLocationWithoutACountryFallsBackToItsRegionBeforeTheOperator() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.orange)]"])
        let inBavaria = #"{"id":1,"city":"Katowice","latitude":50,"longitude":19,"region":{"id":7,"countryCode":"DE","name":"Bayern"}}"#

        let code = catalog.countryCode(of: try station(operatorJSON: Self.orange, location: inBavaria))
        #expect(code == "DE")
    }

    @Test func aNetworksIdTakesItsOperatorsCountrysPrefixWherever() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.orange)]", "countries": "[\(Self.poland),\(Self.czechia)]"])
        let inCzechia = #"{"id":1,"countryCode":"CZ","city":"Katowice","latitude":50,"longitude":19}"#

        let label = catalog.networksIDLabel(for: try station(operatorJSON: nil, location: inCzechia))
        #expect(label == "N!32008")
        #expect(catalog.networksIDLabel(for: try station(operatorJSON: nil, location: nil)) == "N!32008")
    }
}
