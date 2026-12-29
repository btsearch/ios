import CoreLocation
import Testing
@testable import towerbird

@MainActor
struct MapSearchCoordinateTests {
    private let warsaw = CLLocationCoordinate2D(latitude: 52.2297, longitude: 21.0122)
    private let sameLatitudeElsewhere = CLLocationCoordinate2D(latitude: 52.2297, longitude: 16.9252)

    @Test
    func aPlaceNameFoundForAnotherPointIsDropped() {
        var result = MapSearchModel.CoordinateResult(warsaw, keepingNameOf: nil)
        result.name("Poznań", foundAt: sameLatitudeElsewhere)
        #expect(result.placeName == nil)
        result.name("Warszawa", foundAt: warsaw)
        #expect(result.placeName == "Warszawa")
    }

    @Test
    func aNewSearchKeepsTheNameOnlyForTheSamePoint() {
        var named = MapSearchModel.CoordinateResult(warsaw, keepingNameOf: nil)
        named.name("Warszawa", foundAt: warsaw)
        #expect(MapSearchModel.CoordinateResult(warsaw, keepingNameOf: named).placeName == "Warszawa")
        #expect(MapSearchModel.CoordinateResult(sameLatitudeElsewhere, keepingNameOf: named).placeName == nil)
    }

    @Test(arguments: ["52.2297, 21.0122", "52.2297 21.0122", "gps:52.2297,21.0122"])
    func coordinatesAreReadWithACommaOrASpace(text: String) throws {
        let found = try #require(MapSearchModel.parseCoordinates(text, within: nil))

        #expect(found.latitude == warsaw.latitude)
        #expect(found.longitude == warsaw.longitude)
    }

    @Test func coordinatesOutsideTheCountriesOrOffTheGlobeAreIgnored() {
        let poland = BBox(west: 14, south: 49, east: 24.2, north: 54.9)

        #expect(MapSearchModel.parseCoordinates("52.2297, 21.0122", within: poland) != nil)
        #expect(MapSearchModel.parseCoordinates("40.7128, -74.0060", within: poland) == nil)
        #expect(MapSearchModel.parseCoordinates("40.7128, -74.0060", within: nil) != nil)
        #expect(MapSearchModel.parseCoordinates("95.5, 21.0122", within: nil) == nil)
        #expect(MapSearchModel.parseCoordinates("52.2297, 190.5", within: nil) == nil)
    }
}
