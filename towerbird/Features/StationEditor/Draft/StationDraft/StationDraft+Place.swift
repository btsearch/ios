import CoreLocation
import Foundation

extension StationDraft {
    var originalPlace: PlaceDraft { PlaceDraft(station?.location) }

    var isMoved: Bool {
        guard let point = form.place.point.coordinate else { return false }
        guard let location = station?.location else { return true }
        return !point.isSame(as: location.coordinate)
    }

    var moveDistance: CLLocationDistance? {
        guard isMoved, let point = form.place.point.coordinate, let location = station?.location else { return nil }
        return Geodesy.distance(location.coordinate, point)
    }

    var isMovingAlone: Bool { station?.location != nil && isMoved && form.place.point.move == .station }

    var joinsExistingLocation: Bool {
        form.place.point.locationID != nil && form.place.point.locationID != station?.location?.id
    }

    var staysAtPlace: Bool {
        !joinsExistingLocation && !(isMoved && form.place.point.move == .station)
    }

    var regionLookupPoint: CLLocationCoordinate2D? {
        isMoved && form.place.point.locationID == nil ? form.place.point.coordinate : nil
    }

    var isRegionFromPoint: Bool {
        !form.place.region.isPicked && form.place.region.matchesPoint
    }

    var invalidCoordinates: (latitude: Bool, longitude: Bool) {
        let point = form.place.point
        guard isPointRequired, !(isNewStation && point.isBlank) else { return (false, false) }
        return (point.latitudeValue == nil, point.longitudeValue == nil)
    }

    var locationMessage: String? {
        let place = form.place
        let point = place.point
        if isPointRequired {
            if point.latitude.isEmpty || point.longitude.isEmpty {
                if isNewStation, point.isBlank { return nil }
                return String(localized: "Coordinates: enter both latitude and longitude.")
            }
            if point.latitudeValue == nil { return Self.rangeMessage(String(localized: "Latitude"), limit: PointDraft.maxLatitude) }
            if point.longitudeValue == nil { return Self.rangeMessage(String(localized: "Longitude"), limit: PointDraft.maxLongitude) }
        }
        guard isRegionUpToDate,
              let operatorCountry = conventions.operatorCountryCode, let regionCountry = place.region.countryCode,
              operatorCountry != regionCountry else { return nil }
        return String(localized: "The operator and the location are in different countries.")
    }

    private static func rangeMessage(_ label: String, limit: Double) -> String {
        let bound = Int(limit)
        return String(localized: "\(label): value from \(String(-bound)) to \(String(bound)).")
    }

    private var isPointRequired: Bool {
        station == nil || station?.location != nil || !form.place.point.isBlank || locationFields() != nil
    }

    private var isRegionUpToDate: Bool {
        form.place.region.isPicked || joinsExistingLocation || form.place.region.matchesPoint
    }

    private var structureChanged: Bool {
        !form.place.structure.isSame(as: originalPlace.structure)
    }

    func locationFields() -> SubmissionChange.LocationFields? {
        let place = form.place
        let original = originalPlace
        let moved = isMoved
        let point = moved ? place.point.coordinate : nil
        var fields = SubmissionChange.LocationFields()
        fields.latitude = point?.latitude
        fields.longitude = point?.longitude
        fields.move = point != nil && station?.location != nil ? place.point.move : nil
        if place.region.isPicked, moved || place.region.id != original.region.id { fields.regionId = place.region.id }
        fields.city = Self.textChange(place.city, from: original.city)
        fields.address = Self.textChange(place.address, from: original.address)
        let leavesStructureBehind = moved && place.point.move == .station && !place.structure.isEmpty
        if structureChanged || leavesStructureBehind {
            let structure = place.structure
            fields.structure = SubmissionChange.LocationFields.Structure(
                type: structure.type?.rawValue,
                ownerId: structure.ownerName == nil ? structure.ownerID : nil,
                ownerName: structure.ownerName,
                note: structure.note.nonBlankValue
            )
        }
        return fields.isEmpty ? nil : fields
    }

    func locationChangeCount(_ fields: SubmissionChange.LocationFields?) -> Int {
        guard let fields else { return 0 }
        let placeCount = [fields.latitude != nil, fields.regionId != nil, fields.city != nil, fields.address != nil].count(where: { $0 })
        return placeCount + (structureChanged ? 1 : 0)
    }
}
