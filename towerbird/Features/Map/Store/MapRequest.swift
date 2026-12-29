import CoreLocation

enum MapRequest {
    case place(CLLocationCoordinate2D, framing: MapFraming, select: MapSelection? = nil, station: Int? = nil, marksPoint: Bool = false)
    case coverage(Station, cellID: Int? = nil)
    case estimatedCoverage(EstimatedStation, cellID: Int? = nil)
    case list(UserList, coordinates: [CLLocationCoordinate2D]? = nil)
    case matches(String)

    var needsWholeMap: Bool {
        if case .matches = self { true } else { false }
    }

    var isAnswerable: Bool {
        guard case let .coverage(station, _) = self else { return true }
        return station.location != nil
    }
}
