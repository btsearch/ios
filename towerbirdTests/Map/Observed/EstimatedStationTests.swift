import Foundation
import Testing
@testable import towerbird

struct EstimatedStationTests {
    private static func site(_ id: Int, _ node: EstimatedSite.Node = .enb(100), operatorID: Int? = 1, latitude: Double = 52) -> EstimatedSite {
        .fixture(
            id: id, node: node, operatorID: operatorID, guests: [2, 9], latitude: latitude, people: id,
            firstSeenOn: "2026-11-0\(id)", lastSeenOn: "2026-12-0\(id)"
        )
    }

    private static let gnb = site(7, .gnb(9))
    private static let gsm = site(2, .gsmCell(lac: 1, cid: 5))
    private static let sites = [gnb, site(6, latitude: 52.1), site(5, .enb(100)), site(4, operatorID: 2), site(3, .enb(200)), gsm]

    @Test
    func aPointHasOneStationPerOperatorInTheSameOrderHoweverItsSitesCome() throws {
        let reversed: [EstimatedSite] = Self.sites.reversed()
        for listed in [Self.sites, reversed] {
            let point = try #require(listed.point(ofSite: 7))

            #expect(point.id == 2)
            #expect(point.stations.map(\.operatorID) == [1, 2])
            #expect(point.station(ofSite: 7)?.siteIDs == [2, 3, 5, 7])
            #expect(point.station(ofSite: 7)?.id == 5)
            #expect(point.stations.map(\.guestOperatorIDs) == [[2, 9], [9]])
            #expect(listed.estimatedPoints().map(\.id) == [2, 6])
            #expect(listed.point(ofSite: 99) == nil)
        }
    }

    @Test
    func theLowestENBNamesTheStationThenTheGNB() throws {
        #expect(Self.sites.point(ofSite: 7)?.station(ofSite: 7)?.title == "4G 100")
        #expect(EstimatedStation(operatorID: 1, sites: [Self.gsm, Self.gnb]).title == "5G 9")
    }

    @Test
    func aStationCountsTheDaysAndPeopleOfAllItsSites() {
        let station = EstimatedStation(operatorID: 1, sites: [Self.gnb, Self.gsm])

        #expect(station.people == 7)
        #expect(station.sightings == Sightings(firstSeenOn: "2026-11-02", lastSeenOn: "2026-12-07"))
    }

    @Test
    func thereIsARowPerOperatorNoneForGuestsAndAMatchedOneOpensTheRealStation() throws {
        let sites: [EstimatedSite] = [
            .fixture(id: 3, node: .enb(3), operatorID: 1, guests: [2]),
            .fixture(id: 4, node: .enb(4), operatorID: 1),
            .fixture(id: 5, node: .enb(5), operatorID: 3, placement: .fit(radiusMeters: 350, confidence: 0.9)),
            .fixture(id: 6, node: .enb(6), operatorID: 4, status: .matched, matched: 77),
        ]
        let point = try #require(sites.point(ofSite: 4))

        #expect(point.stations.map(\.operatorID) == [1, 3, 4])
        #expect(point.stations.map(\.target) == [.estimated(3), .estimated(5), .database(77)])
        #expect(point.stations[0].guestOperatorIDs == [2])
        #expect(point.lead.id == 5)
    }
}
