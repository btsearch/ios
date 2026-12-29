import CoreLocation
import MapLibre
import Testing
import UIKit
@testable import towerbird

@MainActor
struct MapCoordinatorTests {
    @Test func aMapMovedToAnotherTabGivesItsPinsToThatTab() throws {
        let map = MLNMapView(frame: CGRect(x: 0, y: 0, width: 400, height: 800), styleJSON: MapBasemap.placeholderStyle)
        map.setCenter(CLLocationCoordinate2D(latitude: 52, longitude: 21), zoomLevel: 12, animated: false)
        let coordinator = MapCoordinator()
        coordinator.update(from: Self.state(pins: [Self.pin]), in: map)
        let first = UIView()
        let second = UIView()

        _ = coordinator.accessibilityElements(in: first, mapView: map)
        let moved = try #require(coordinator.accessibilityElements(in: second, mapView: map).first as? MarkerAccessibilityElement)

        let container = moved.accessibilityContainer as? UIView
        #expect(container === second)
    }

    private static let pin = MapPin(id: .location(1), latitude: 52, longitude: 21, brands: [], title: "Location 1", heading: nil, countryCode: "PL")

    private static func state(pins: [MapPin]) -> MapRenderState {
        MapRenderState(
            basemap: .openStreetMap,
            pins: pins,
            drawnLayers: [],
            microwaveLinks: Revised([], revision: 0),
            plannedEMF: Revised([], revision: 0),
            estimatedSites: Revised([], revision: 0),
            layers: MapLayerPreferences(),
            showsMeasureCircle: false,
            savedMeasurements: [],
            showsUserLocation: false
        )
    }
}
