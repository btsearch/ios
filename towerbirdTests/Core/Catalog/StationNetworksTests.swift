import Foundation
import Testing
@testable import towerbird

@MainActor
struct StationNetworksTests {
    private static let plus = #"{"id":1,"countryCode":"PL","brandId":1,"name":"Plus","shortCode":"Plus","sortPriority":1,"primaryPlmn":"26001","links":[],"plmns":[{"plmn":"26001"},{"plmn":"26011"}]}"#
    private static let tMobile = #"{"id":5,"countryCode":"PL","brandId":2,"name":"T-Mobile","shortCode":"TMPL","sortPriority":2,"primaryPlmn":"26002","links":[],"plmns":[{"plmn":"26002"}]}"#
    private static let orange = #"{"id":6,"countryCode":"PL","brandId":3,"name":"Orange","shortCode":"OPL","sortPriority":3,"primaryPlmn":"26003","links":[],"plmns":[{"plmn":"26003"},{"plmn":"26013"}]}"#
    private static let play = #"{"id":4,"countryCode":"PL","brandId":4,"name":"Play","shortCode":"P4","sortPriority":4,"primaryPlmn":"26006","links":[]}"#
    private static let brands = ##"[{"id":1,"slug":"plus","name":"Plus","color":"#00A651"},{"id":2,"slug":"t-mobile","name":"T-Mobile","color":"#E20074"},{"id":3,"slug":"orange","name":"Orange","color":"#FF7900"},{"id":4,"slug":"play","name":"Play","color":"#6D2C91"}]"##

    private func station(cellPlmns: [String]) throws -> Station {
        let plmns = cellPlmns.map { "\"\($0)\"" }.joined(separator: ",")
        return try decoded(Station.self, #"{"id":1,"siteId":"1","operatorId":6,"status":"active","isConfirmed":true,"operator":\#(Self.orange),"cells":[{"id":1,"rat":"lte","plmns":[\#(plmns)]}]}"#)
    }

    @Test func theOwnersMainCodeIsNeverAnExtraNetwork() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.plus),\(Self.tMobile),\(Self.orange),\(Self.play)]", "brands": Self.brands])
        let shared = try station(cellPlmns: ["26003", "26006", "26002"])
        let own = try station(cellPlmns: ["26003"])

        #expect(StationNetworks(catalog: catalog, station: shared).networks(of: try #require(shared.cells?.first)).map(\.name) == ["T-Mobile", "Play"])
        #expect(StationNetworks(catalog: catalog, station: own).networks(of: try #require(own.cells?.first)).isEmpty)
    }

    @Test func anUnknownOrAmbiguousCodeIsOtherNeverItsCode() throws {
        let sharingPlay = Self.play.replacingOccurrences(of: #""links":[]"#, with: #""links":[],"plmns":[{"plmn":"26006"},{"plmn":"26001"}]"#)
        let catalog = try makeCatalog(["operators": "[\(Self.plus),\(sharingPlay)]"])
        let station = try station(cellPlmns: ["26003", "99999", "26001"])

        let marks = StationNetworks(catalog: catalog, station: station).networks(of: try #require(station.cells?.first))

        #expect(marks.count == 1)
        #expect(marks.first?.name == nil)
        #expect(marks.first?.id == nil)
        #expect(marks.first?.brand.isOther == true)
    }

    @Test func onlyNetworksEveryCellSharesAreSharedByAll() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.plus),\(Self.tMobile),\(Self.orange),\(Self.play)]", "brands": Self.brands])
        let station = try station(cellPlmns: ["26003", "26002"])
        let networks = StationNetworks(catalog: catalog, station: station)
        let same = try decoded([Cell].self, #"[{"id":1,"rat":"lte","plmns":["26003","26002"]},{"id":2,"rat":"nr","plmns":["26002","26003"]}]"#)
        let mixed = try decoded([Cell].self, #"[{"id":1,"rat":"lte","plmns":["26003","26002"]},{"id":2,"rat":"nr","plmns":["26003","26006"]}]"#)

        #expect(networks.sharedByAll(same).map(\.name) == ["T-Mobile"])
        #expect(networks.sharedByAll(mixed).isEmpty)
        #expect(networks.sharedByAll([]).isEmpty)
    }

    @Test func guestOperatorsNameTheStationsNetworksInsteadOfItsCells() throws {
        let catalog = try makeCatalog(["operators": "[\(Self.plus),\(Self.tMobile),\(Self.orange),\(Self.play)]", "brands": Self.brands])
        let hosting = try decoded(Station.self, #"{"id":1,"siteId":"1","operatorId":6,"status":"active","isConfirmed":true,"operator":\#(Self.orange),"guestOperatorIds":[4,6,5],"cells":[{"id":1,"rat":"lte","plmns":["26003","26001"]}]}"#)
        let plain = try station(cellPlmns: ["26003", "26001"])

        #expect(StationNetworks(catalog: catalog, station: hosting).networks(of: hosting).map(\.name) == ["T-Mobile", "Play"])
        #expect(StationNetworks(catalog: catalog, station: plain).networks(of: plain).map(\.name) == ["Plus"])
    }
}
