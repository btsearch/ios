import CoreLocation
import Testing
@testable import towerbird

struct PlannedEMFSpotTests {
    private static let plus = brand(1, color: "#24B570", priority: 3)
    private static let play = brand(2, color: "#8549CE", priority: 1)
    private static let orange = brand(3, color: "#FF7900", priority: 2)
    private static let twin = brand(9, color: "#24B570", priority: 9)
    private static let brands = [plus, play, orange, twin]

    private static let location = pin(7, brands: [orange], stationIDs: [42])

    private static func brand(forOperatorID id: Int?) -> OperatorBrand {
        brands.first { $0.id == "brand-\(id ?? 0)" } ?? .other
    }

    private static func measurement(stationID: Int?, metersAway: Double, operatorID: Int = 3) -> PlannedEMFMeasurement {
        let point = Geodesy.destination(from: location.coordinate, distance: metersAway, bearing: 90)
        return PlannedEMFMeasurement(
            siteId: "LDZ0412",
            operatorId: operatorID,
            stationId: stationID,
            startsOn: nil,
            endsOn: nil,
            laboratory: nil,
            location: .init(latitude: point.latitude, longitude: point.longitude, city: nil, address: nil)
        )
    }

    private static func spots(_ measurements: [PlannedEMFMeasurement], on pins: [MapPin] = [location]) -> [PlannedEMFSpot] {
        PlannedEMFSpot.spots(from: measurements, on: pins, brand: brand(forOperatorID:))
    }

    @Test func aLinkedFrameSnapsOntoItsLocationOnlyWithinTenMetres() throws {
        let near = try #require(Self.spots([Self.measurement(stationID: 42, metersAway: 9.5)]).first)
        #expect(near.locationID == 7)
        #expect(near.id == MapSelection.location(7).featureID)

        let far = Self.measurement(stationID: 42, metersAway: 11)
        let kept = try #require(Self.spots([far]).first)
        #expect(kept.locationID == nil, "a farther dot keeps its own point")
        #expect(kept.latitude == far.location.latitude)
        #expect(kept.longitude == far.location.longitude)
    }

    @Test func aFrameIsNeverMergedByDistanceAlone() {
        #expect(Self.spots([Self.measurement(stationID: nil, metersAway: 0)]).first?.locationID == nil, "no station named")
        #expect(Self.spots([Self.measurement(stationID: 43, metersAway: 0)]).first?.locationID == nil, "a station not at this location")
    }

    @Test func aRegisterPinNeverTakesAFrame() {
        let register = MapPin(id: .register(7), latitude: Self.location.latitude, longitude: Self.location.longitude, brands: [Self.orange], title: "Site", heading: nil, countryCode: "PL", stationIDs: [42])

        #expect(Self.spots([Self.measurement(stationID: 42, metersAway: 0)], on: [register]).first?.locationID == nil)
    }

    @Test func aSnappedFrameIsDrawnOnTheDotAndOpensTheLocation() throws {
        let spot = try #require(Self.spots([Self.measurement(stationID: 42, metersAway: 5)]).first)

        #expect(spot.locationID == 7)
        #expect(spot.latitude == Self.location.latitude)
        #expect(spot.longitude == Self.location.longitude)
    }

    @Test func framesAtOnePlaceShareOneSpot() {
        let spots = Self.spots([
            Self.measurement(stationID: 42, metersAway: 1),
            Self.measurement(stationID: 42, metersAway: 3, operatorID: 1),
            Self.measurement(stationID: nil, metersAway: 400),
        ])

        #expect(spots.count == 2)
        #expect(spots.first?.entries.count == 2)
        #expect(spots.first?.brands == [Self.orange, Self.plus])
    }

    @Test func aFramesRingMatchesTheDotsSlices() throws {
        let shared = Self.pin(8, brands: [Self.plus, Self.play, Self.orange], stationIDs: [51, 52, 53])
        let measured = [(1, 51), (2, 52), (3, 53)]
        func colors(_ order: [(Int, Int)]) throws -> [UInt32] {
            let measurements = order.map { Self.measurement(stationID: $0.1, metersAway: 1, operatorID: $0.0) }
            return try #require(Self.spots(measurements, on: [shared]).first).brands.map(\.hex)
        }

        let dot = try Self.dotImage(of: shared)
        #expect(dot == MarkerImage.pie(colors: try colors(measured), ring: .standard).name)
        #expect(try colors(measured) == colors(measured.reversed()), "the same operators draw the same frame")
    }

    @Test func twoBrandsOfOneColourGiveTwoArcsAsTheDotGivesTwoSlices() throws {
        let shared = Self.pin(8, brands: [Self.plus, Self.twin], stationIDs: [51, 52])
        let measurements = [
            Self.measurement(stationID: 51, metersAway: 1, operatorID: 1),
            Self.measurement(stationID: 52, metersAway: 1, operatorID: 9),
        ]

        let colors = try #require(Self.spots(measurements, on: [shared]).first).brands.map(\.hex)

        #expect(colors.count == 2)
        #expect(try Self.dotImage(of: shared) == MarkerImage.pie(colors: colors, ring: .standard).name)
    }

    private static func dotImage(of pin: MapPin) throws -> String {
        let feature = try #require(MapFeatures.points([pin]).shape.shapes.first)
        return try #require(feature.attribute(forKey: FeatureKey.image) as? String)
    }

    private static func brand(_ id: Int, color: String, priority: Int) -> OperatorBrand {
        OperatorBrand(
            Operator(id: id, countryCode: "PL", brandId: id, name: "Operator \(id)", shortCode: nil, sortPriority: priority, primaryPlmn: nil, conventions: nil, links: [], plmns: nil),
            brand: Brand(id: id, name: "Brand \(id)", color: color, logo: nil)
        )
    }

    private static func pin(_ id: Int, brands: [OperatorBrand], stationIDs: [Int]) -> MapPin {
        MapPin(id: .location(id), latitude: 50.25, longitude: 19.05, brands: brands, title: "Example Town", heading: nil, countryCode: "PL", stationIDs: stationIDs)
    }
}
