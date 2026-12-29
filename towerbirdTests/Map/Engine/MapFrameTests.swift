import CoreLocation
import MapLibre
import Testing
@testable import towerbird

@MainActor
struct MapFrameTests {
    private static let size = CGSize(width: 400, height: 300)

    @Test
    func pointsLandWhereTheMapEngineDrawsThem() {
        let center = CLLocationCoordinate2D(latitude: 52.2, longitude: 21.0)
        let frame = MapFrame(center: center, zoom: 13.4, size: Self.size)
        let map = MLNMapView(frame: CGRect(origin: .zero, size: Self.size), styleJSON: MapBasemap.placeholderStyle)
        map.setCenter(center, zoomLevel: 13.4, animated: false)

        for place in [center, CLLocationCoordinate2D(latitude: 52.206, longitude: 20.99), CLLocationCoordinate2D(latitude: 52.193, longitude: 21.012)] {
            let drawn = map.convert(place, toPointTo: map)
            let point = frame.point(of: place)
            #expect(abs(point.x - drawn.x) < 0.5)
            #expect(abs(point.y - drawn.y) < 0.5)
        }
    }

    @Test(arguments: [
        BBox(west: 14, south: 49, east: 24, north: 54.8),
        BBox(west: 20.9, south: 52.0, east: 20.95, north: 52.6),
    ])
    func aFittedBoxKeepsItsPaddingOnTheTighterSide(box: BBox) {
        let frame = MapFrame(fitting: box, padding: 0.1, in: Self.size)
        let topLeft = frame.point(of: CLLocationCoordinate2D(latitude: box.north, longitude: box.west))
        let bottomRight = frame.point(of: CLLocationCoordinate2D(latitude: box.south, longitude: box.east))
        let fill = max((bottomRight.x - topLeft.x) / Self.size.width, (bottomRight.y - topLeft.y) / Self.size.height)

        #expect(abs(fill - 1 / 1.2) < 1e-6)
        #expect(abs(topLeft.x + bottomRight.x - Self.size.width) < 1e-6)
        #expect(abs(topLeft.y + bottomRight.y - Self.size.height) < 1e-6)
    }
}
