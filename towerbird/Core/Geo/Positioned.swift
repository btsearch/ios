import CoreLocation

protocol Positioned {
    var latitude: Double { get }
    var longitude: Double { get }
}

extension Positioned {
    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}
