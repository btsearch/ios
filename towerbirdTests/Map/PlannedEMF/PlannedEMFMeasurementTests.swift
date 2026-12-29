import Foundation
import Testing
@testable import towerbird

struct PlannedEMFMeasurementTests {
    @Test func aBlankCityOrAddressDecodesAsNone() throws {
        let json = #"{"latitude":50.1,"longitude":19.9,"city":" ","address":"\n"}"#

        let place = try JSONDecoder().decode(PlannedEMFMeasurement.Place.self, from: Data(json.utf8))

        #expect(place.city == nil)
        #expect(place.address == nil)
        #expect(place.latitude == 50.1)
    }

    @Test func aFilledAddressIsTrimmed() throws {
        let json = #"{"latitude":50.1,"longitude":19.9,"city":"Kraków","address":" ul. Długa 1 "}"#

        let place = try JSONDecoder().decode(PlannedEMFMeasurement.Place.self, from: Data(json.utf8))

        #expect(place.city == "Kraków")
        #expect(place.address == "ul. Długa 1")
    }

    @Test func theSoonestMeasurementComesFirstAndOnesWithoutADateLast() {
        let rows = [nil, "2027-02-01", "2027-01-10"].map { day in
            PlannedEMFMeasurement(
                siteId: nil, operatorId: nil, stationId: nil, startsOn: day, endsOn: nil, laboratory: nil,
                location: .init(latitude: 50.1, longitude: 19.9, city: nil, address: nil)
            )
        }

        let ordered = PlannedEMFMeasurement.ordered(rows, brand: { _ in .other })

        #expect(ordered.map(\.startsOn) == ["2027-01-10", "2027-02-01", nil])
    }
}
