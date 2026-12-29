import Foundation

struct StationRef: Decodable, Hashable, Sendable, StationIdentifiable {
    struct Place: Decodable, Hashable, Sendable {
        let city: String?
        let address: String?
    }

    let id: Int
    let siteId: String?
    let nodeName: String?
    let operatorId: Int?
    let location: Place?
}
