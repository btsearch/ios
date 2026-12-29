import MapKit
import MapLibre
import Testing
@testable import towerbird

@MainActor
struct MapViewportTests {
    private static let target = CLLocationCoordinate2D(latitude: 52.0, longitude: 19.0)

    private static func mapView(tilt: CGFloat) -> MLNMapView {
        let view = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 800), styleJSON: MapBasemap.placeholderStyle)
        view.setCenter(target, zoomLevel: 14, animated: false)
        let camera = view.camera
        camera.pitch = tilt
        view.setCamera(camera, animated: false)
        view.setCenter(target, zoomLevel: 14, animated: false)
        return view
    }

    private static func degreesAcross(_ points: Double, zoom: Double) -> Double {
        points * 360 / (512 * pow(2, zoom))
    }

    @Test func theFlatRegionIsWhatTheViewShowsUntilted() {
        let view = Self.mapView(tilt: 0)
        let viewport = view.viewport

        #expect(!view.isTilted)
        #expect(abs(viewport.zoom - 14) < 1e-6)
        #expect(abs(viewport.flatRegion.span.longitudeDelta - Self.degreesAcross(400, zoom: 14)) < 1e-6)
        #expect(abs(viewport.flatRegion.span.latitudeDelta - Self.degreesAcross(800, zoom: 14) * cos(52 * .pi / 180)) < 1e-6)
        #expect(abs(viewport.flatRegion.center.latitude - Self.target.latitude) < 1e-6)
        #expect(abs(viewport.flatRegion.center.longitude - Self.target.longitude) < 1e-6)
    }

    @Test func aTiltedCameraAsksForAtMostOneAndAHalfTimesTheUntiltedView() {
        let view = Self.mapView(tilt: 60)
        let viewport = view.viewport
        let flat = viewport.flatRegion
        let region = viewport.region

        #expect(view.isTilted)
        let reachNorth = flat.center.latitude + flat.span.latitudeDelta * 1.5 / 2
        let reachSouth = flat.center.latitude - flat.span.latitudeDelta * 1.5 / 2
        let reachWest = flat.center.longitude - flat.span.longitudeDelta * 1.5 / 2
        let reachEast = flat.center.longitude + flat.span.longitudeDelta * 1.5 / 2
        #expect(abs(region.center.latitude + region.span.latitudeDelta / 2 - reachNorth) < 1e-6)
        #expect(region.center.latitude - region.span.latitudeDelta / 2 >= reachSouth - 1e-9)
        #expect(region.center.longitude - region.span.longitudeDelta / 2 >= reachWest - 1e-9)
        #expect(region.center.longitude + region.span.longitudeDelta / 2 <= reachEast + 1e-9)
    }

    @Test func theTiltedBoxNeverReachesPastWhatIsOnScreen() {
        let view = Self.mapView(tilt: 60)
        let region = view.viewport.region
        let visible = view.visibleCoordinateBounds

        #expect(region.center.latitude - region.span.latitudeDelta / 2 >= visible.sw.latitude - 1e-9)
        #expect(region.center.latitude + region.span.latitudeDelta / 2 <= visible.ne.latitude + 1e-9)
        #expect(region.center.longitude - region.span.longitudeDelta / 2 >= visible.sw.longitude - 1e-9)
        #expect(region.center.longitude + region.span.longitudeDelta / 2 <= visible.ne.longitude + 1e-9)
    }

    @Test func anIntersectionKeepsOnlyTheSharedPart() throws {
        let visible = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (51.999 + 52.5) / 2, longitude: 19.0),
            span: MKCoordinateSpan(latitudeDelta: 52.5 - 51.999, longitudeDelta: 0.02)
        )
        let reach = MKCoordinateRegion(center: Self.target, span: MKCoordinateSpan(latitudeDelta: 0.2, longitudeDelta: 0.4))

        let shared = try #require(visible.intersection(reach))

        #expect(abs(shared.center.latitude - shared.span.latitudeDelta / 2 - 51.999) < 1e-9)
        #expect(abs(shared.center.latitude + shared.span.latitudeDelta / 2 - 52.1) < 1e-9)
        #expect(abs(shared.center.longitude - shared.span.longitudeDelta / 2 - 18.99) < 1e-9)
        #expect(abs(shared.center.longitude + shared.span.longitudeDelta / 2 - 19.01) < 1e-9)
    }

    @Test func regionsThatDoNotMeetHaveNoIntersection() {
        let here = MKCoordinateRegion(center: Self.target, span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1))
        let there = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 53.0, longitude: 19.0), span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1))

        #expect(here.intersection(there) == nil)
    }

    @Test func zoomCountsFiveHundredTwelvePointTiles() throws {
        let region = MKCoordinateRegion(center: Self.target, span: MKCoordinateSpan(latitudeDelta: 1, longitudeDelta: 360.0 / 4))

        #expect(abs(MapZoom.level(of: region, width: 1024) - 3) < 1e-9)
        #expect(MapZoom.level(of: region, width: 0) == 0)
        #expect(abs(MapZoom.degreesPerPoint(at: 0) - 360.0 / 512) < 1e-12)
        let fitted = try #require(MapZoom.level(fitting: 1, in: CGSize(width: 512, height: 512), at: 60))
        #expect(abs(fitted - log2(360 * 0.5)) < 1e-9)
        #expect(MapZoom.level(fitting: 0, in: CGSize(width: 512, height: 512), at: 0) == nil)
    }
}
