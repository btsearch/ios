import CoreLocation
import Foundation

struct PlannedEMFMeasurement: Decodable, Hashable, Sendable {
    struct Laboratory: Decodable, Hashable, Sendable {
        let name: String
        let accreditationNumber: String?
    }

    struct Place: Decodable, Hashable, Sendable {
        let latitude: Double
        let longitude: Double
        let city: String?
        let address: String?
    }

    let siteId: String?
    let operatorId: Int?
    let stationId: Int?
    let startsOn: String?
    let endsOn: String?
    let laboratory: Laboratory?
    let location: Place

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude) }

    var laboratoryText: String? {
        guard let laboratory else { return nil }
        guard let number = laboratory.accreditationNumber else { return laboratory.name }
        return "\(laboratory.name) (\(number))"
    }

    var period: String? {
        guard let first = APIDate.day(startsOn) ?? APIDate.day(endsOn) else { return nil }
        let last = APIDate.day(endsOn) ?? first
        guard last > first else { return first.formatted(date: .abbreviated, time: .omitted) }
        return (first..<last).formatted(Date.IntervalFormatStyle(date: .abbreviated, time: .omitted))
    }

    static func ordered(_ entries: [PlannedEMFMeasurement], brand: (Int?) -> OperatorBrand) -> [PlannedEMFMeasurement] {
        entries.sorted { lhs, rhs in
            if lhs.startsOn != rhs.startsOn {
                guard let left = lhs.startsOn else { return false }
                guard let right = rhs.startsOn else { return true }
                return left < right
            }
            return brand(lhs.operatorId).rank < brand(rhs.operatorId).rank
        }
    }
}

extension PlannedEMFMeasurement.Place {
    private enum CodingKeys: String, CodingKey {
        case latitude, longitude, city, address
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            latitude: try container.decode(Double.self, forKey: .latitude),
            longitude: try container.decode(Double.self, forKey: .longitude),
            city: try container.decodeIfPresent(String.self, forKey: .city)?.nonBlankValue,
            address: try container.decodeIfPresent(String.self, forKey: .address)?.nonBlankValue
        )
    }
}
