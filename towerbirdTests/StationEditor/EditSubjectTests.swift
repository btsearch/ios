import Foundation
import Testing
@testable import towerbird

@MainActor
struct EditSubjectTests {
    private static let czechOperatorID = 20

    private static var czechOperator: EditJSON {
        var json = EditFixtures.operatorJSON(czechOperatorID, name: "O2 Czech Republic", shortCode: "O2CZ", priority: 5, plmn: "23002")
        json["countryCode"] = "CZ"
        return json
    }

    private let catalog = EditFixtures.catalog(operators: EditFixtures.operators + [czechOperator])

    private func region(_ id: Int, _ countryCode: String) -> Region {
        EditFixtures.decode(Region.self, ["id": id, "countryCode": countryCode, "name": "Region \(id)"])
    }

    @Test func anOperatorFromAnotherCountryKeepsTheStationsLocationCountry() {
        let station = EditFixtures.station()
        let subject = EditSubject(station: station, operatorID: Self.czechOperatorID, regionCountry: nil)

        #expect(catalog.countryCode(of: subject) == "PL")
    }

    @Test func aProposedRegionComesBeforeTheCurrentLocation() {
        let draft = EditFixtures.draft(EditFixtures.station(), catalog: catalog)
        #expect(catalog.countryCode(of: draft.subject) == "PL")

        draft.setRegion(region(40, "CZ"))

        #expect(catalog.countryCode(of: draft.subject) == "CZ")
    }

    @Test func aStationWithoutALocationTakesTheProposedOperatorsCountryThenItsOwn() {
        let station = EditFixtures.station(location: nil)

        #expect(catalog.countryCode(of: EditSubject(station: station, operatorID: Self.czechOperatorID, regionCountry: nil)) == "CZ")
        #expect(catalog.countryCode(of: EditSubject(station: station, operatorID: 999, regionCountry: nil)) == "PL", "an operator the catalog doesn't know")
    }

    @Test func aNewStationFollowsItsRegionBeforeItsOperator() {
        #expect(catalog.countryCode(of: EditSubject(station: nil, operatorID: EditFixtures.orangeID, regionCountry: "CZ")) == "CZ")
        #expect(catalog.countryCode(of: EditSubject(station: nil, operatorID: Self.czechOperatorID, regionCountry: nil)) == "CZ")
        #expect(catalog.countryCode(of: EditSubject(station: nil, operatorID: nil, regionCountry: nil)) == nil)
    }
}
