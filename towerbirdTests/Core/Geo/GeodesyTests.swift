import CoreLocation
import Testing
@testable import towerbird

struct GeodesyTests {
    private let warsaw = CLLocationCoordinate2D(latitude: 52.2297, longitude: 21.0122)
    private let krakow = CLLocationCoordinate2D(latitude: 50.0647, longitude: 19.9450)

    private func point(_ latitude: Double, _ longitude: Double) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    @Test func distanceIsHaversine() {
        #expect(abs(Geodesy.distance(warsaw, krakow) - 252_000) < 1_000)
        #expect(abs(Geodesy.distance(warsaw, warsaw)) < 1e-9)
        #expect(abs(Geodesy.distance(point(0, 0), point(1, 0)) - 111_195) < 1)
    }

    @Test func bearingIsClockwiseFromNorth() {
        #expect(abs(Geodesy.bearing(from: point(0, 0), to: point(1, 0))) < 1e-9)
        #expect(abs(Geodesy.bearing(from: point(0, 0), to: point(0, 1)) - 90) < 1e-9)
        #expect(abs(Geodesy.bearing(from: point(1, 0), to: point(0, 0)) - 180) < 1e-9)
        #expect(abs(Geodesy.bearing(from: point(0, 1), to: point(0, 0)) - 270) < 1e-9)
        #expect((190.0...200.0).contains(Geodesy.bearing(from: warsaw, to: krakow)))
    }
}
