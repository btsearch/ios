import CoreLocation
import Foundation

struct PlaceDraft: Codable, Equatable {
    var point = PointDraft()
    var region = RegionChoice()
    var city = ""
    var address = ""
    var structure = StructureDraft()

    static let cityMaxLength = 100

    init(_ location: Location?) {
        point = PointDraft(location)
        region = RegionChoice(id: location?.regionId ?? location?.region?.id, countryCode: location?.region?.countryCode)
        city = location?.city ?? ""
        address = location?.address ?? ""
        structure = StructureDraft(location?.structure)
    }

    init(register location: OfficialLocation) {
        point = PointDraft(latitude: Formatting.plainNumber(location.latitude), longitude: Formatting.plainNumber(location.longitude))
        region = RegionChoice(id: location.regionId ?? location.region?.id, countryCode: location.regionCountryCode)
        city = (location.city ?? "").limited(toUTF16: Self.cityMaxLength)
        address = location.address ?? ""
    }
}

struct PointDraft: Codable, Equatable {
    var latitude = ""
    var longitude = ""
    var locationID: Int?
    var move = LocationMove.station
    var joinedStationCount = 0

    static let maxLatitude = 90.0
    static let maxLongitude = 180.0
    private static let coordinateMaxLength = 20
    private static let mapPointScale = 1_000_000.0

    var isBlank: Bool {
        latitude.isEmpty && longitude.isEmpty
    }

    var latitudeValue: Double? { Self.parse(latitude, limit: Self.maxLatitude) }
    var longitudeValue: Double? { Self.parse(longitude, limit: Self.maxLongitude) }

    var coordinate: CLLocationCoordinate2D? {
        .at(latitude: latitudeValue, longitude: longitudeValue)
    }

    static func coordinateInput(_ text: String) -> String {
        String(text.filter { $0.isASCII && ($0.isNumber || $0 == "." || $0 == "," || $0 == "-") }.prefix(coordinateMaxLength))
    }

    static func rounded(_ point: CLLocationCoordinate2D) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: (point.latitude * mapPointScale).rounded() / mapPointScale,
            longitude: (point.longitude * mapPointScale).rounded() / mapPointScale
        )
    }

    private static func parse(_ text: String, limit: Double) -> Double? {
        guard let value = Double(text.replacingOccurrences(of: ",", with: ".")),
              value.isFinite, (-limit...limit).contains(value) else { return nil }
        return value
    }
}

extension PointDraft {
    init(_ location: Location?) {
        latitude = location.map { Formatting.plainNumber($0.latitude) } ?? ""
        longitude = location.map { Formatting.plainNumber($0.longitude) } ?? ""
        locationID = location?.id
    }
}

struct RegionChoice: Codable, Equatable {
    var id: Int?
    var countryCode: String?
    var isPicked = false
    var isUnverified = false
    var atPoint: Int?

    var matchesPoint: Bool { atPoint != nil && atPoint == id }
}

struct StructureDraft: Codable, Equatable {
    var type: StructureType?
    var ownerID: Int?
    // Proposed by name, never together with an owner ID
    var ownerName: String?
    var note = ""

    static let noteMaxLength = 150
    static let ownerNameMaxLength = 100

    static func proposedName(from text: String) -> String? {
        text.trimmingCharacters(in: .whitespacesAndNewlines).limited(toUTF16: ownerNameMaxLength).nonBlankValue
    }

    init(_ structure: Structure? = nil) {
        type = structure?.type
        ownerID = structure?.owner?.id
        note = structure?.note ?? ""
    }

    var isEmpty: Bool {
        type == nil && ownerID == nil && ownerName == nil && note.nonBlankValue == nil
    }

    func isSame(as other: StructureDraft) -> Bool {
        type == other.type && ownerID == other.ownerID && ownerName == other.ownerName && note.nonBlankValue == other.note.nonBlankValue
    }
}
