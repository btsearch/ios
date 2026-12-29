import CoreLocation
import Foundation

enum DirectionsApp: String, CaseIterable, Identifiable {
    case apple, google, waze
    var id: String { rawValue }
    var title: String {
        switch self {
        case .apple: String(localized: "Apple Maps")
        case .google: String(localized: "Google Maps")
        case .waze: "Waze"
        }
    }

    func url(to coordinate: CLLocationCoordinate2D) -> URL? {
        let latitude = coordinate.latitude
        let longitude = coordinate.longitude
        switch self {
        case .apple: return URL(string: "maps://?daddr=\(latitude),\(longitude)&dirflg=d")
        case .google: return URL(string: "https://www.google.com/maps/dir/?api=1&destination=\(latitude),\(longitude)")
        case .waze: return URL(string: "https://waze.com/ul?ll=\(latitude),\(longitude)&navigate=yes")
        }
    }
}
