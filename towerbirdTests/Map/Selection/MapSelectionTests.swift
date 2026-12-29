import MapLibre
import Testing
@testable import towerbird

struct MapSelectionTests {
    @Test(arguments: [
        MapSelection.location(42),
        .register(7),
        .plannedEMF("db-42"),
        .plannedEMF("point-52.1,21"),
        .estimatedSite(9001),
    ])
    func aFeatureIDReadsBackAsTheSelectionItCameFrom(selection: MapSelection) {
        #expect(selection.featureID.flatMap(MapSelection.init(featureID:)) == selection)
    }

    @Test(arguments: ["", "db-", "db-x", "links-", "uke-1.5", "station-3"])
    func anIDNoSelectionWroteIsNotRead(featureID: String) {
        #expect(MapSelection(featureID: featureID) == nil)
    }

    @Test func aPinsDotAndWedgesCarryTheIDThatHidesThemWhenFocused() {
        let pin = MapPin(id: .location(5), latitude: 52, longitude: 21, brands: [], title: "Location 5", heading: nil, countryCode: "PL", sectors: [MapSector(azimuth: .degrees(90), brand: .other)])
        let expected = MapSelection.location(5).featureID

        let azimuths = MapFeatures.azimuths([pin], style: AzimuthStyle(spread: 60, length: 200, showsLabels: true))
        let shapes = MapFeatures.points([pin]).shape.shapes + azimuths.wedges

        #expect(shapes.count == 2)
        #expect(shapes.allSatisfy { ($0 as? MLNFeature)?.identifier as? String == expected })
        #expect(azimuths.labels.map { ($0 as? MLNFeature)?.attribute(forKey: FeatureKey.id) as? String } == [expected])
    }

    @Test func anEstimatedRingIsTappedBackToItsSite() throws {
        let site = EstimatedSite.fixture(id: 77, node: .gnb(5), operatorID: nil)
        let ring = EstimatedRing([site].estimatedPoints()[0]) { _ in .other }

        let feature = try #require(MapFeatures.estimatedSites([ring]).shape.shapes.first)
        let id = try #require(feature.identifier as? String)

        #expect(MapSelection(featureID: id) == .estimatedSite(77))
    }

    @Test func aPlannedEMFFrameIsTappedBackToItsSpot() throws {
        let spot = PlannedEMFSpot(id: "point-52.1,21", latitude: 52.1, longitude: 21, locationID: nil, entries: [], brands: [.other])

        let frame = try #require(MapFeatures.plannedEMF([spot], isDark: false).shape.shapes.first)
        let id = try #require(frame.identifier as? String)

        #expect(MapSelection(featureID: id) == .plannedEMF(spot.id))
    }
}
