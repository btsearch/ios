import CoreLocation
import Foundation

struct Licensee: Codable, Identifiable, Hashable, Sendable {
    let id: Int
    let name: String
    let operatorId: Int?
    let brandId: Int?

    var displayName: String {
        var result = ""
        var capitalizeNext = true
        for character in name.lowercased() {
            result += capitalizeNext ? character.uppercased() : String(character)
            capitalizeNext = character == " " || character == "-"
        }
        return result
    }
}

extension Optional<Licensee> {
    var displayName: String { self?.displayName ?? .unknownOperator }
}

struct MicrowaveLink: Decodable, Identifiable, Sendable {
    struct Equipment: Decodable, Hashable, Sendable {
        struct Manufacturer: Decodable, Hashable, Sendable {
            let id: Int
            let name: String
        }

        let id: Int
        let name: String
        let manufacturer: Manufacturer?

        var title: String { [manufacturer?.name, name].compactMap { $0 }.joined(separator: " ") }
    }

    struct Permit: Decodable, Sendable {
        let number: String?
        let kind: PermitKind?
        // A day such as `2028-08-29`
        let expiresOn: String?
    }

    struct End: Decodable, Sendable, Positioned {
        let latitude: Double
        let longitude: Double
        let groundHeightMeters: Double?
        let city: String?
        let street: String?
        let antenna: Equipment?
        let antennaGainDbi: Double?
        let antennaHeightMeters: Double?
        let eirpDbm: Double?
        let transmitter: Equipment?
        let noiseFigureDb: Double?

        var address: String? {
            String.commaJoined(street, city).nonBlankValue
        }
    }

    let id: Int
    let sourceKey: String
    let licenseeId: Int?
    let permit: Permit
    let frequencyMhz: Double
    let channelNumber: Int?
    let channelWidthMhz: Double?
    let polarization: String?
    let modulation: String?
    // Usually plain Mbps, but registers also write values like `2x1000`
    let capacity: String?
    let specsAsOf: Date?
    let tx: End
    let rx: End
    let createdAt: Date?
    let updatedAt: Date?
    let licensee: Licensee?
}
