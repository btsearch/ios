import Foundation

enum StationTarget: Hashable, Sendable {
    case database(Int)
    case register(Int)
    case estimated(Int)

    var stationID: Int? {
        switch self {
        case let .database(id): id
        case .register, .estimated: nil
        }
    }

    var officialSiteID: Int? {
        switch self {
        case .database, .estimated: nil
        case let .register(id): id
        }
    }

    var estimatedSiteID: Int? {
        switch self {
        case .database, .register: nil
        case let .estimated(id): id
        }
    }
}
