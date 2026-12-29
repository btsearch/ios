import Foundation

struct UserList: Decodable, Identifiable, Hashable, Sendable {
    struct Counts: Decodable, Hashable, Sendable {
        let stations: Int
        let officialSites: Int?
    }

    struct OperatorCount: Decodable, Hashable, Sendable {
        let operatorId: Int
        let count: Int
    }

    struct Items: Decodable, Hashable, Sendable {
        let stationIds: [Int]?
        let officialSiteIds: [Int]?
    }

    let id: String
    let name: String
    let description: String?
    let isPublic: Bool
    let isOwner: Bool?
    var notificationsEnabled: Bool?
    let itemCounts: Counts?
    let operatorCounts: [OperatorCount]?
    let items: Items?

    var stationCount: Int {
        (itemCounts?.stations ?? items?.stationIds?.count ?? 0) + (itemCounts?.officialSites ?? items?.officialSiteIds?.count ?? 0)
    }
}
