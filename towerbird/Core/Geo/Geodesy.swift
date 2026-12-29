import CoreLocation
import Foundation

enum Geodesy {
    static let earthRadius = 6_371_000.0
    static let metersPerDegree = earthRadius * .pi / 180

    private static let arcStep: Double = 4
    private static let circleSegments = 128

    static func distance(_ a: CLLocationCoordinate2D, _ b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let deltaLat = (b.latitude - a.latitude) * .pi / 180
        let deltaLon = (b.longitude - a.longitude) * .pi / 180
        let h = sin(deltaLat / 2) * sin(deltaLat / 2) + cos(lat1) * cos(lat2) * sin(deltaLon / 2) * sin(deltaLon / 2)
        return earthRadius * 2 * atan2(sqrt(h), sqrt(1 - h))
    }

    static func bearing(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) -> Double {
        let lat1 = a.latitude * .pi / 180
        let lat2 = b.latitude * .pi / 180
        let deltaLon = (b.longitude - a.longitude) * .pi / 180
        let y = sin(deltaLon) * cos(lat2)
        let x = cos(lat1) * sin(lat2) - sin(lat1) * cos(lat2) * cos(deltaLon)
        return (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
    }

    static func destination(from start: CLLocationCoordinate2D, distance: Double, bearing: Double) -> CLLocationCoordinate2D {
        let angularDistance = distance / earthRadius
        let heading = bearing * .pi / 180
        let lat1 = start.latitude * .pi / 180
        let lon1 = start.longitude * .pi / 180
        let lat2 = asin(sin(lat1) * cos(angularDistance) + cos(lat1) * sin(angularDistance) * cos(heading))
        let lon2 = lon1 + atan2(sin(heading) * sin(angularDistance) * cos(lat1), cos(angularDistance) - sin(lat1) * sin(lat2))
        return CLLocationCoordinate2D(latitude: lat2 * 180 / .pi, longitude: lon2 * 180 / .pi)
    }

    static func circle(center: CLLocationCoordinate2D, radius: Double) -> [CLLocationCoordinate2D] {
        (0...circleSegments).map { destination(from: center, distance: radius, bearing: Double($0) * 360 / Double(circleSegments)) }
    }

    static func arc(center: CLLocationCoordinate2D, radius: Double, from start: Double, to end: Double) -> [CLLocationCoordinate2D] {
        let span = end - start
        let steps = max(2, Int((abs(span) / arcStep).rounded(.up)))
        return (0...steps).map { destination(from: center, distance: radius, bearing: start + span * Double($0) / Double(steps)) }
    }

    static func wedge(center: CLLocationCoordinate2D, radius: Double, from start: Double, to end: Double, inner: Double = 0) -> [CLLocationCoordinate2D] {
        let rim = arc(center: center, radius: radius, from: start, to: end)
        guard inner > 0 else { return [center] + rim + [center] }
        return rim + arc(center: center, radius: inner, from: start, to: end).reversed() + [rim[0]]
    }

    static func planarDistanceSquared(_ point: CLLocationCoordinate2D, _ center: CLLocationCoordinate2D) -> Double {
        let deltaLat = point.latitude - center.latitude
        let deltaLon = (point.longitude - center.longitude) * cos(center.latitude * .pi / 180)
        return deltaLat * deltaLat + deltaLon * deltaLon
    }
}

extension CLLocationCoordinate2D {
    static func at(latitude: Double?, longitude: Double?) -> CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    func isSame(as other: CLLocationCoordinate2D) -> Bool {
        latitude == other.latitude && longitude == other.longitude
    }

    // Microwave links order their ends by this text, so its format must not change
    var exactKey: String { "\(latitude.exactText),\(longitude.exactText)" }
}

extension CLLocationCoordinate2D? {
    func isSame(as other: CLLocationCoordinate2D?) -> Bool {
        switch (self, other) {
        case let (a?, b?): a.isSame(as: b)
        case (nil, nil): true
        default: false
        }
    }
}

extension Double {
    var exactText: String {
        self == rounded() && abs(self) < 1e15 ? String(Int64(self)) : "\(self)"
    }
}
