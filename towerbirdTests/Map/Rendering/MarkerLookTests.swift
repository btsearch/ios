import Testing
@testable import towerbird

struct MarkerLookTests {
    private static func brand(_ id: Int?) -> OperatorBrand {
        guard let id else { return .other }
        return OperatorBrand(
            Operator(id: id, countryCode: "PL", brandId: id, name: "Operator \(id)", shortCode: nil, sortPriority: id, primaryPlmn: nil, conventions: nil, links: [], plmns: nil),
            brand: Brand(id: id, name: "Brand \(id)", color: "#00000\(id)", logo: nil)
        )
    }

    @Test func guestOperatorsFollowTheOwnersInBothStationShapes() throws {
        let mapStations = [
            MapLocation.Station(operatorId: 1, status: .inactive, sectors: nil, guestOperatorIds: [3], id: 10),
            MapLocation.Station(operatorId: 2, status: .inactive, sectors: nil, guestOperatorIds: nil, id: 11),
        ]
        var first = StationTestFixtures.station(id: 10, operatorID: 1)
        first["status"] = "inactive"
        first["guestOperatorIds"] = [3]
        var second = StationTestFixtures.station(id: 11, operatorID: 2)
        second["status"] = "inactive"
        let listed: [Station] = try [StationTestFixtures.decode(first), StationTestFixtures.decode(second)]

        let onMap = MarkerLook(stations: mapStations, brand: Self.brand)
        let inList = MarkerLook(stations: listed, brand: Self.brand)

        #expect(onMap.brands == [Self.brand(1), Self.brand(2), Self.brand(3)])
        #expect(onMap.ring == .inactive)
        #expect(inList == onMap)
    }
}
