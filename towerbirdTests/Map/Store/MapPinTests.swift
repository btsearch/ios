import Testing
@testable import towerbird

struct MapPinTests {
    private static let orange = brand(1, color: "#FF7900", priority: 1)
    private static let play = brand(2, color: "#8549CE", priority: 2)
    private static let lookup = PlaceLookup(brands: [1: orange, 2: play])

    @Test func registerAzimuthsComeFromPermitSectorsOnceEachWith360AsOmniAndNoneLeftOut() {
        let site = OfficialSite(
            id: 1,
            siteId: "52782",
            operatorId: 1,
            stationId: nil,
            status: .inService,
            permits: [Self.permit(120, 240), Self.permit(120, 360, nil)],
            location: nil,
            sourceKey: nil,
            sourceRef: nil,
            createdAt: nil,
            updatedAt: nil
        )
        let location = OfficialLocation(id: 41, countryCode: "PL", city: nil, address: nil, latitude: 50.0, longitude: 19.0, sites: [site], regionId: nil, region: nil, precisionMeters: nil, sourceRef: nil)

        let pin = MapPin(location, lookup: Self.lookup)

        #expect(pin.id == .register(41))
        #expect(pin.sectors.map(\.azimuth) == [.degrees(120), .degrees(240), .omni])
        #expect(pin.sectors.allSatisfy { $0.brand == Self.orange })
    }

    @Test func stationsAtOnePlaceKeepTheirOmniSectorsApartFromNorth() {
        let location = Self.mapLocation(stations: [
            MapLocation.Station(operatorId: 1, status: .active, sectors: [Sector(id: 1, azimuth: 0), Sector(id: 2, azimuth: nil)], guestOperatorIds: nil, id: 10),
            MapLocation.Station(operatorId: 2, status: .active, sectors: [Sector(id: 3, azimuth: nil)], guestOperatorIds: nil, id: 11),
        ])

        let sectors = MapPin(location, lookup: Self.lookup).sectors

        func brands(at azimuth: Azimuth) -> Set<OperatorBrand> {
            Set(sectors.filter { $0.azimuth == azimuth }.map(\.brand))
        }
        #expect(brands(at: .degrees(0)) == [Self.orange])
        #expect(brands(at: .omni) == [Self.orange, Self.play])
        #expect(sectors.count == 3)
    }

    @Test func aPinCountsItsStationsOnlyWhenEveryIdIsKnown() {
        let known = Self.mapLocation(stations: [Self.station(operatorID: 1, id: 10), Self.station(operatorID: 2, id: 11)])
        let partial = Self.mapLocation(stations: [Self.station(operatorID: 1, id: 10), Self.station(operatorID: 2, id: nil)])

        #expect(MapPin(known, lookup: Self.lookup).stationIDs == [10, 11])
        #expect(MapPin(partial, lookup: Self.lookup).stationIDs.isEmpty)
    }

    @Test func guestOperatorsShareTheDotAndUnknownOperatorsShowAsOther() {
        let location = Self.mapLocation(stations: [
            MapLocation.Station(operatorId: 1, status: .active, sectors: nil, guestOperatorIds: [2], id: 10),
            MapLocation.Station(operatorId: 99, status: .active, sectors: nil, guestOperatorIds: nil, id: 11),
        ])

        let pin = MapPin(location, lookup: Self.lookup)

        #expect(pin.brands == [Self.orange, .other, Self.play])
    }

    @Test func theRingFollowsTheStationsStatuses() {
        let waiting = Self.mapLocation(stations: [
            MapLocation.Station(operatorId: 1, status: .awaitingCells, sectors: nil, guestOperatorIds: nil, id: 10),
            MapLocation.Station(operatorId: 2, status: .awaitingCells, sectors: nil, guestOperatorIds: nil, id: 11),
        ])

        #expect(MapPin(waiting, lookup: Self.lookup).ring == .awaitingCells)
    }

    private static func mapLocation(stations: [MapLocation.Station]) -> MapLocation {
        MapLocation(id: 41, countryCode: "PL", regionId: nil, city: "Example Town", address: nil, latitude: 50.0, longitude: 19.0, stations: stations)
    }

    private static func station(operatorID: Int, id: Int?) -> MapLocation.Station {
        MapLocation.Station(operatorId: operatorID, status: .active, sectors: nil, guestOperatorIds: nil, id: id)
    }

    private static func permit(_ azimuths: Int?...) -> Permit {
        Permit(
            id: 1,
            number: nil,
            kind: .permit,
            expiresOn: nil,
            status: nil,
            createdAt: nil,
            label: nil,
            sectors: azimuths.map { Permit.PermitSector(azimuth: $0, antennaHeightMeters: nil, antennaType: nil) },
            datasets: nil
        )
    }

    private static func brand(_ id: Int, color: String, priority: Int) -> OperatorBrand {
        OperatorBrand(
            Operator(id: id, countryCode: "PL", brandId: id, name: "Operator \(id)", shortCode: nil, sortPriority: priority, primaryPlmn: nil, conventions: nil, links: [], plmns: nil),
            brand: Brand(id: id, name: "Brand \(id)", color: color, logo: nil)
        )
    }
}
