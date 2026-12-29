import CoreLocation
import Foundation
import Testing
@testable import towerbird

struct EstimatedSitesTests {
    private static let red = OperatorBrand(brand: Brand(id: 1, name: "Red", color: "#FF0000", logo: nil))
    private static let blue = OperatorBrand(brand: Brand(id: 2, name: "Blue", color: "#0000FF", logo: nil))

    private static func brand(_ id: Int?) -> OperatorBrand {
        switch id {
        case 1: red
        case 2: blue
        default: .other
        }
    }

    private static func site(_ id: Int, node: EstimatedSite.Node = .enb(100), operatorID: Int? = 1, guests: [Int] = [], isPublic: Bool = true, isMine: Bool = false) -> EstimatedSite {
        .fixture(id: id, node: node, operatorID: operatorID, guests: guests, isPublic: isPublic, isMine: isMine)
    }

    @Test
    func aListKeepsOnlySitesWithAPositionAndAKnownNode() throws {
        let json = """
        {"data": [
          {"id": 1, "node": "enb", "enbid": 60213, "operatorId": 1, "guestOperatorIds": [2], "countryCode": "PL",
           "latitude": 52.1, "longitude": 21.2, "placement": {"kind": "fit", "radiusMeters": 350, "confidence": 0.9},
           "evidence": {"people": 3}, "status": "suggested", "matchedStationId": null, "suggestedStationId": 7, "isPublic": true,
           "firstSeenOn": "2026-11-01", "lastSeenOn": "2026-12-12", "cells": [{"id": 5, "rat": "lte", "bandId": 3, "clid": 11}]},
          {"id": 2, "node": "gnb", "gnbid": 9, "operatorId": 1, "guestOperatorIds": [], "latitude": null, "longitude": null,
           "placement": null, "evidence": null, "status": "unmatched", "matchedStationId": null, "suggestedStationId": null, "isPublic": true},
          {"id": 3, "node": "satellite", "operatorId": 1, "guestOperatorIds": [], "latitude": 1, "longitude": 2,
           "placement": {"kind": "location", "probability": 0.8}, "evidence": null, "status": "unmatched", "matchedStationId": null,
           "suggestedStationId": null, "isPublic": true},
          {"id": 4, "node": "umtsCell", "rnc": 12, "cid": 345, "operatorId": null, "guestOperatorIds": [], "latitude": 1, "longitude": 2,
           "placement": {"kind": "observedSite", "observedSiteId": 77, "probability": 0.8}, "evidence": null, "status": "unmatched", "matchedStationId": null,
           "suggestedStationId": null, "isPublic": false, "notPublicReasons": ["unconfirmed", "somethingNew"], "regionId": 7}
        ], "paging": {"total": 9}}
        """
        let page = try JSONDecoder().decode(Page<ObservedSiteRecord>.self, from: Data(json.utf8))
        let sites = page.data.compactMap { $0.site(isMine: false) }

        #expect(sites.map(\.id) == [1, 4])
        let first = try #require(sites.first)
        #expect(first.title == "4G 60213")
        #expect(first.operatorIDs == [1, 2])
        #expect(first.placement == .fit(radiusMeters: 350, confidence: 0.9))
        #expect(first.people == 3)
        #expect(first.status == .suggested)
        #expect(first.cells.first?.clid == 11)
        #expect(sites[1].title == "3G 12:345")
        #expect(sites[1].placement == .snap(.estimatedSite(77), probability: 0.8))
        #expect(sites[1].notPublicReasons == [.unconfirmed, .other])
        #expect(!sites[1].waitsForConfirmation)
        #expect(sites[1].regionId == 7)
    }

    @Test
    func anOwnSiteAtItsStationKnowsHowFarTheFitIs() throws {
        func site(fit: String) throws -> EstimatedSite? {
            let json = """
            {"id": 5, "node": "enb", "enbid": 1, "operatorId": 1, "guestOperatorIds": [], "latitude": 52.0, "longitude": 21.0,
             "placement": {"kind": "station", "stationId": 3, "address": "Polna 3", "city": "Gniezno"\(fit)},
             "evidence": null, "status": "matched", "matchedStationId": 3, "suggestedStationId": null, "isPublic": false}
            """
            return try JSONDecoder().decode(ObservedSiteRecord.self, from: Data(json.utf8)).site(isMine: true)
        }
        let own = try #require(try site(fit: #", "fit": {"latitude": 52.0, "longitude": 21.01, "radiusMeters": 300, "confidence": 0.9}"#))
        guard case let .atStation(stationID, address, _, spotMeters) = own.placement else { throw Unexpected() }
        let meters = try #require(spotMeters)

        #expect(stationID == 3)
        #expect(address == "Polna 3")
        #expect(abs(meters - 684) < 5)
        #expect(try site(fit: "")?.placement == .atStation(stationID: 3, address: "Polna 3", city: "Gniezno"))
    }

    @Test
    func theFilterMatchesAnyOfTheSitesNetworksAndItsTechnology() {
        let shared = Self.site(1, node: .enb(1), operatorID: 1, guests: [2])
        let stationSite = Self.site(2, node: .station(4), operatorID: 3)

        #expect(EstimatedSiteFilter(operatorIDs: [2]).matches(shared))
        #expect(!EstimatedSiteFilter(operatorIDs: [3]).matches(shared))
        #expect(EstimatedSiteFilter(rats: [.lte]).matches(shared))
        #expect(!EstimatedSiteFilter(rats: [.nr]).matches(shared))
        #expect(EstimatedSiteFilter(rats: [.umts]).matches(stationSite))
        #expect(EstimatedSiteFilter(rats: [.gsm, .nr]).matches(stationSite))
        #expect(!EstimatedSiteFilter(rats: [.lte]).matches(stationSite))
        #expect(EstimatedSiteFilter().matches(stationSite))
    }

    @Test
    func anOpenSiteStaysDrawnWhenTheFiltersOrTheLoadDropIt() {
        let filter = EstimatedSiteFilter(operatorIDs: [2])
        let open = Self.site(1)
        let covered = Self.site(3)

        #expect(filter.drawn([open, Self.site(2, operatorID: 2)], keeping: [open]).map(\.id) == [2, 1])
        #expect(filter.drawn([Self.site(2, operatorID: 2)], keeping: []).map(\.id) == [2])
        #expect(EstimatedSiteFilter().drawn([open], keeping: [open]).map(\.id) == [1])
        #expect(filter.drawn([], keeping: [open, covered, open]).map(\.id) == [1, 3])
    }

    @Test(arguments: [0.0, 52.0])
    func theSearchAroundASiteIsAsWideAsItIsHighAtAnyLatitude(latitude: Double) {
        let box = SitesNearby(around: CLLocationCoordinate2D(latitude: latitude, longitude: 21), meters: 4_000).bbox
        let height = Geodesy.distance(CLLocationCoordinate2D(latitude: box.south, longitude: 21), CLLocationCoordinate2D(latitude: box.north, longitude: 21))
        let width = Geodesy.distance(CLLocationCoordinate2D(latitude: latitude, longitude: box.west), CLLocationCoordinate2D(latitude: latitude, longitude: box.east))

        #expect(abs(height - 4_000) < 1)
        #expect(abs(width - 4_000) < 1)
    }

    @Test
    func theOwnCopyWinsOverEveryonesCopy() {
        let merged = EstimatedSite.merged(mine: [Self.site(1, isPublic: false, isMine: true)], everyone: [Self.site(1), Self.site(2)])

        #expect(merged.map(\.id) == [1, 2])
        #expect(merged[0].isMine)
    }

    @Test
    func aRingHasOneArcPerNetworkAndADashWhileOnlyItsOwnerSeesIt() {
        let shared = EstimatedRing([Self.site(1, guests: [2, 1])].estimatedPoints()[0], brand: Self.brand)
        let unknown = EstimatedRing([Self.site(2, operatorID: nil, isPublic: false)].estimatedPoints()[0], brand: Self.brand)

        #expect(shared.colors == [0xFF0000, 0x0000FF])
        #expect(!shared.isDashed)
        #expect(shared.accessibilityLabel.hasSuffix("Red, Blue"))
        #expect(unknown.colors == [OperatorBrand.other.hex])
        #expect(unknown.isDashed)
    }

    @Test
    func operatorsAtOnePointShareARingThatIsDashedWhileOneOfTheirSitesIsNotPublic() {
        let rings = [Self.site(4, operatorID: 2, isPublic: false), Self.site(3), Self.site(5, node: .gnb(100))]
            .estimatedPoints()
            .map { EstimatedRing($0, brand: Self.brand) }

        #expect(rings.map(\.id) == [3])
        #expect(rings.first?.colors == [0xFF0000, 0x0000FF])
        #expect(rings.first?.isDashed == true)
    }

    @Test
    func theOverflowNamesTheFirstListTheServerCut() {
        let full = EstimatedSitesPage(sites: [], returned: 10, total: 10)
        let cut = EstimatedSitesPage(sites: [], returned: 200, total: 512)

        #expect(EstimatedSitesOverflow([full, nil]) == nil)
        #expect(EstimatedSitesOverflow([full, cut]) == EstimatedSitesOverflow([cut]))
        #expect(EstimatedSitesOverflow([cut])?.total == 512)
        #expect(EstimatedSitesOverflow([cut])?.shown == 200)
    }

    private struct Unexpected: Error {}
}
