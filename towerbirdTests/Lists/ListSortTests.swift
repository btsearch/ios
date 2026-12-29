import Foundation
import Testing
@testable import towerbird

@MainActor
struct ListSortTests {
    private static func entry(_ id: Int, city: String? = nil, located: Bool = true, siteID: String? = nil, updatedAt: String? = nil) throws -> ListEntry {
        var station: [String: Any] = ["id": id, "siteId": siteID ?? String(id), "status": "active", "isConfirmed": false, "operatorId": 1]
        if located {
            var location: [String: Any] = ["id": id, "latitude": 50.0, "longitude": 19.0]
            location["city"] = city
            station["location"] = location
        }
        station["updatedAt"] = updatedAt
        let data = try JSONSerialization.data(withJSONObject: station)
        return .database(try JSONDecoder.api.decode(Station.self, from: data))
    }

    private static func ids(_ entries: [ListEntry]) -> [Int] {
        entries.compactMap(\.station?.id)
    }

    @Test func cityOrderFollowsTheAlphabetAndPutsBlankAndMissingCitiesLast() throws {
        let entries = [try Self.entry(1, city: "Zabrze"), try Self.entry(2, city: " "), try Self.entry(3, city: "Gliwice"), try Self.entry(4, located: false), try Self.entry(5, city: "Lublin")]
        let catalog = try makeCatalog([:])

        #expect(Self.ids(ListSort.city.sorted(entries, catalog: catalog)) == [3, 5, 1, 2, 4])
    }

    @Test func stationIdsOfOneOperatorSortByValue() throws {
        let entries = [try Self.entry(1, siteID: "BT10"), try Self.entry(2, siteID: "BT9"), try Self.entry(3, siteID: "BT100")]

        #expect(Self.ids(ListSort.brand.sorted(entries, catalog: try makeCatalog([:]))) == [2, 1, 3])
    }

    @Test func theRecentlyUpdatedComeFirstAndUndatedOnesLast() throws {
        let entries = [
            try Self.entry(1, updatedAt: "2025-01-01T10:00:00.000Z"),
            try Self.entry(2),
            try Self.entry(3, updatedAt: "2025-06-01T10:00:00.000Z"),
            try Self.entry(4),
        ]

        #expect(Self.ids(ListSort.updated.sorted(entries, catalog: try makeCatalog([:]))) == [3, 1, 2, 4])
    }
}
