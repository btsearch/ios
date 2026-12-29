import CoreLocation

extension MeasuredCell.Geometry {
    private static let narrowSpreadDegrees = 120.0
    private static let sectorHalfWidthDegrees = 60.0
    private static let nearStationMeters = 300.0

    func pointsAway(from azimuth: Azimuth?, station: CLLocationCoordinate2D?) -> Bool {
        guard let degrees = azimuth?.degrees, spreadDegrees < Self.narrowSpreadDegrees, !isMeasuredOff(station) else { return false }
        return Azimuth.turn(from: bearingDegrees, to: Double(degrees)) - spreadDegrees / 2 > Self.sectorHalfWidthDegrees
    }

    private func isMeasuredOff(_ station: CLLocationCoordinate2D?) -> Bool {
        guard let origin, let station else { return false }
        return Geodesy.distance(origin.coordinate, station) > Self.nearStationMeters
    }
}

extension MeasuredCell {
    func physicalID(unlike databaseCell: Cell?) -> Int? {
        physicalID == databaseCell?.physicalID ? nil : physicalID
    }
}
