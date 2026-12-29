import CoreLocation
import SwiftUI

struct MapFrame: Hashable {
    let latitude: Double
    let longitude: Double
    let zoom: Double
    let size: CGSize

    var center: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    init(center: CLLocationCoordinate2D, zoom: Double, size: CGSize) {
        latitude = center.latitude
        longitude = center.longitude
        self.zoom = zoom
        self.size = size
    }

    init(around center: CLLocationCoordinate2D, meters: CLLocationDistance, in size: CGSize, verticalInset: CGFloat = 0) {
        let clear = CGSize(width: size.width, height: size.height - verticalInset * 2)
        self.init(center: center, zoom: MapZoom.level(fitting: meters / Geodesy.metersPerDegree, in: clear, at: center.latitude) ?? 0, size: size)
    }

    init(fitting box: BBox, padding: Double, in size: CGSize) {
        let topLeft = Self.world(CLLocationCoordinate2D(latitude: box.north, longitude: box.west))
        let bottomRight = Self.world(CLLocationCoordinate2D(latitude: box.south, longitude: box.east))
        let share = 1 + padding * 2
        let scale = min(size.width / ((bottomRight.x - topLeft.x) * share), size.height / ((bottomRight.y - topLeft.y) * share))
        let middle = CGPoint(x: (topLeft.x + bottomRight.x) / 2, y: (topLeft.y + bottomRight.y) / 2)
        self.init(center: Self.coordinate(at: middle), zoom: max(log2(scale / MapZoom.tileSide), 0), size: size)
    }

    func point(of coordinate: CLLocationCoordinate2D) -> CGPoint {
        let scale = MapZoom.tileSide * pow(2, zoom)
        let place = Self.world(coordinate)
        let middle = Self.world(center)
        return CGPoint(x: size.width / 2 + (place.x - middle.x) * scale, y: size.height / 2 + (place.y - middle.y) * scale)
    }

    func path(through coordinates: [CLLocationCoordinate2D]) -> Path {
        Path { path in
            path.addLines(coordinates.map(point(of:)))
            path.closeSubpath()
        }
    }

    private static func world(_ coordinate: CLLocationCoordinate2D) -> CGPoint {
        let latitude = coordinate.latitude * .pi / 180
        return CGPoint(x: (coordinate.longitude + 180) / 360, y: (1 - asinh(tan(latitude)) / .pi) / 2)
    }

    private static func coordinate(at world: CGPoint) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: atan(sinh(.pi * (1 - 2 * world.y))) * 180 / .pi, longitude: world.x * 360 - 180)
    }
}
