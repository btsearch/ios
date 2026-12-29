import CoreLocation
import MapKit

struct BBox: Decodable, Hashable, Sendable {
    var west: Double
    var south: Double
    var east: Double
    var north: Double

    private static let minimumFitSpan: CLLocationDistance = 2500
    private static let keptMargin = 0.1

    init(west: Double, south: Double, east: Double, north: Double) {
        self.west = west
        self.south = south
        self.east = east
        self.north = north
    }

    init(region: MKCoordinateRegion) {
        west = region.center.longitude - region.span.longitudeDelta / 2
        east = region.center.longitude + region.span.longitudeDelta / 2
        south = region.center.latitude - region.span.latitudeDelta / 2
        north = region.center.latitude + region.span.latitudeDelta / 2
    }

    init?(enclosing coordinates: [CLLocationCoordinate2D]) {
        let latitudes = coordinates.map(\.latitude)
        let longitudes = coordinates.map(\.longitude)
        guard let south = latitudes.min(), let north = latitudes.max(), let west = longitudes.min(), let east = longitudes.max() else { return nil }
        let minimumLatitudeSpan = Self.minimumFitSpan / Geodesy.metersPerDegree
        let minimumLongitudeSpan = minimumLatitudeSpan / cos((south + north) / 2 * .pi / 180)
        let latitudeMargin = max(minimumLatitudeSpan - (north - south), 0) / 2
        let longitudeMargin = max(minimumLongitudeSpan - (east - west), 0) / 2
        self.init(west: west - longitudeMargin, south: south - latitudeMargin, east: east + longitudeMargin, north: north + latitudeMargin)
    }

    var unwrappedEast: Double {
        east < west ? east + 360 : east
    }

    static func enclosing(_ boxes: [BBox]) -> BBox? {
        guard let west = boxes.map(\.west).min(), let south = boxes.map(\.south).min(),
              let east = boxes.map(\.unwrappedEast).max(), let north = boxes.map(\.north).max()
        else { return nil }
        return BBox(west: west, south: south, east: east, north: north)
    }

    func contains(_ other: BBox) -> Bool {
        west <= other.west && east >= other.east && south <= other.south && north >= other.north
    }

    func contains(_ coordinate: CLLocationCoordinate2D) -> Bool {
        guard coordinate.latitude >= south, coordinate.latitude <= north else { return false }
        return longitudesOverlap(coordinate.longitude, coordinate.longitude)
    }

    func intersects(_ other: BBox) -> Bool {
        guard south <= other.north, north >= other.south else { return false }
        return longitudesOverlap(other.west, other.unwrappedEast)
    }

    func trimmed(to span: MKCoordinateSpan, keeping place: CLLocationCoordinate2D) -> BBox {
        let (west, east) = Self.trim(west, east, to: span.longitudeDelta, keeping: place.longitude)
        let (south, north) = Self.trim(south, north, to: span.latitudeDelta, keeping: place.latitude)
        return BBox(west: west, south: south, east: east, north: north)
    }

    private static func trim(_ low: Double, _ high: Double, to length: Double, keeping place: Double) -> (Double, Double) {
        guard high - low > length else { return (low, high) }
        let margin = length * keptMargin
        let start = min(max((low + high - length) / 2, place - length + margin), place - margin)
        return (start, start + length)
    }

    func expanded(by degrees: Double) -> BBox {
        BBox(west: west - degrees, south: south - degrees, east: unwrappedEast + degrees, north: north + degrees)
    }

    func snapped(divisions: Double, margin: Double = 0) -> BBox {
        let width = unwrappedEast - west
        let height = north - south
        let grid = pow(2, floor(log2(max(width, height, 0.0005) / divisions)))
        let widened = BBox(west: west - width * margin, south: south - height * margin, east: unwrappedEast + width * margin, north: north + height * margin)
        return widened.aligned(toGrid: grid)
    }

    func aligned(toGrid cell: Double) -> BBox {
        BBox(
            west: floor(west / cell) * cell,
            south: max(floor(south / cell) * cell, -90),
            east: ceil(unwrappedEast / cell) * cell,
            north: min(ceil(north / cell) * cell, 90)
        )
    }

    // West is past east when the box crosses 180, the server reads that as wrapping
    var query: String {
        let longitudes = unwrappedEast - west >= 360 ? (-180.0, 180.0) : (Self.wrapped(west), Self.wrapped(unwrappedEast, eastEdge: true))
        return [longitudes.0, max(south, -90), longitudes.1, min(north, 90)].map { String(format: "%.5f", $0) }.joined(separator: ",")
    }

    private func longitudesOverlap(_ otherWest: Double, _ otherEast: Double) -> Bool {
        let east = unwrappedEast
        if east - west >= 360 || otherEast - otherWest >= 360 { return true }
        let turns = floor((west - otherWest) / 360) * 360
        return west - turns <= otherEast || east - turns >= otherWest + 360
    }

    private static func wrapped(_ longitude: Double, eastEdge: Bool = false) -> Double {
        let wrapped = (longitude + 180).truncatingRemainder(dividingBy: 360)
        let value = (wrapped < 0 ? wrapped + 360 : wrapped) - 180
        return eastEdge && value == -180 ? 180 : value
    }
}
