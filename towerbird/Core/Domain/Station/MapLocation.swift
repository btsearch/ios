import Foundation

struct MapLocation: Decodable, Sendable, AddressedPlace, Positioned {
    struct Station: Decodable, Sendable {
        let operatorId: Int?
        let status: StationStatus?
        let sectors: [Sector]?
        let guestOperatorIds: [Int]?
        let id: Int?
    }

    let id: Int
    let countryCode: String?
    let regionId: Int?
    let city: String?
    let address: String?
    let latitude: Double
    let longitude: Double
    let stations: [Station]?

    var region: Region? { nil }
}
