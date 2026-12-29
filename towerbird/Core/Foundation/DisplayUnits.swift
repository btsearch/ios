import CoreLocation
import Foundation

enum UnitSystem: String, CaseIterable, Identifiable {
    case metric, imperial
    var id: String { rawValue }
    var title: String {
        switch self {
        case .metric: String(localized: "Metric", comment: "Unit system: meters and kilometers")
        case .imperial: String(localized: "Imperial", comment: "Unit system: feet and miles")
        }
    }
}

enum CoordinateFormat: String, CaseIterable, Identifiable {
    case decimal, dms
    var id: String { rawValue }
    var title: String { self == .decimal ? String(localized: "Decimal degrees") : String(localized: "Degrees, minutes, seconds") }
    var example: String { format(CLLocationCoordinate2D(latitude: 52.23157, longitude: 21.00672)) }

    func format(_ coordinate: CLLocationCoordinate2D) -> String {
        self == .decimal ? Formatting.coordinate(coordinate) : Formatting.dmsCoordinate(coordinate)
    }
}
