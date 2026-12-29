import CoreLocation
import Testing
import UIKit
@testable import towerbird

struct FittedCameraTests {
    private static let size = CGSize(width: 402, height: 874)
    private static let padding = UIEdgeInsets(top: 74, left: 40, bottom: 499, right: 76)
    private static let place = CLLocationCoordinate2D(latitude: 52.23, longitude: 21.01)
    private static let minimumZoom = 12.05

    private static func camera(for box: BBox) -> FittedCamera {
        FittedCamera(fitting: box, around: place, in: size, padding: padding, minimumZoom: minimumZoom)
    }

    private static func isUncovered(_ coordinate: CLLocationCoordinate2D, by camera: FittedCamera) -> Bool {
        let point = MapFrame(center: camera.center, zoom: camera.zoom, size: size).point(of: coordinate)
        return CGRect(origin: .zero, size: size).inset(by: padding).insetBy(dx: -0.5, dy: -0.5).contains(point)
    }

    @Test(arguments: [
        BBox(west: 21.01, south: 52.23, east: 21.31, north: 52.43),
        BBox(west: 20.71, south: 52.03, east: 21.01, north: 52.23),
    ])
    func anAreaTooWideForTheMinimumZoomKeepsThePlaceInView(box: BBox) {
        let camera = Self.camera(for: box)

        #expect(abs(camera.zoom - Self.minimumZoom) < 1e-6)
        #expect(camera.zoom >= Self.minimumZoom)
        #expect(Self.isUncovered(Self.place, by: camera))
    }

    @Test func aSmallAreaIsShownWholeAndCloser() {
        let box = BBox(west: 21.0, south: 52.225, east: 21.02, north: 52.235)
        let camera = Self.camera(for: box)

        #expect(camera.zoom > Self.minimumZoom + 1)
        #expect(Self.isUncovered(CLLocationCoordinate2D(latitude: box.north, longitude: box.west), by: camera))
        #expect(Self.isUncovered(CLLocationCoordinate2D(latitude: box.south, longitude: box.east), by: camera))
    }
}
