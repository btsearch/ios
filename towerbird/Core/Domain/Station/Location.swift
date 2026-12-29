import CoreLocation
import Foundation

protocol AddressedPlace {
    var id: Int { get }
    var city: String? { get }
    var address: String? { get }
    var regionId: Int? { get }
    var region: Region? { get }
}

extension AddressedPlace {
    var placeName: String? { city?.nonBlankValue ?? address?.nonBlankValue }

    var streetAddress: String? { city?.nonBlankValue == nil ? nil : address?.nonBlankValue }

    var addressTitle: String? { address?.nonBlankValue ?? city?.nonBlankValue }
}

struct Location: Decodable, Identifiable, Sendable, AddressedPlace, Positioned {
    let id: Int
    let countryCode: String?
    let regionId: Int?
    let city: String?
    let address: String?
    let structure: Structure?
    let latitude: Double
    let longitude: Double
    let createdAt: Date?
    let updatedAt: Date?
    let region: Region?
    let stations: [Station]?

    static func numberedTitle(_ id: Int) -> String {
        String(localized: "Location #\(String(id))")
    }

    func hasStation(_ stationID: Int) -> Bool {
        stations?.contains { $0.id == stationID } == true
    }
}

extension Location: RevisionedRecord {}
