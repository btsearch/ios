import Testing
@testable import towerbird

@MainActor
struct NetworkCodeTests {
    private static let orange = #"{"id":6,"countryCode":"PL","name":"Orange","primaryPlmn":"26003","links":[],"plmns":[{"plmn":"26003"},{"plmn":"26034"}]}"#

    private func code(operatorID: Int = 6, cells: [[String]]) throws -> String? {
        let catalog = try makeCatalog(["operators": "[\(Self.orange)]"])
        let list = cells.enumerated().map { index, plmns in
            #"{"id":\#(index),"rat":"lte","plmns":[\#(plmns.map { "\"\($0)\"" }.joined(separator: ","))]}"#
        }
        let station = try decoded(Station.self, #"{"id":1,"siteId":"1","operatorId":\#(operatorID),"status":"active","isConfirmed":true,"cells":[\#(list.joined(separator: ","))]}"#)
        return catalog.networkCode(of: station)
    }

    @Test func theOperatorsMostBroadcastNetworkWins() throws {
        #expect(try code(cells: [["26034", "26002"], ["26034", "26002"], ["26003", "26002"]]) == "260 34")
    }

    @Test func aTieGoesToTheMainNetwork() throws {
        #expect(try code(cells: [["26034"], ["26003"]]) == "260 03")
    }

    @Test func cellsThatNameNoneOfItsNetworksLeaveTheMainOne() throws {
        #expect(try code(cells: [["26002"]]) == "260 03")
        #expect(try code(cells: []) == "260 03")
    }

    @Test func anUnknownOperatorHasNoCode() throws {
        #expect(try code(operatorID: 99, cells: [["26003"]]) == nil)
    }
}
