import CoreLocation
import MapLibre
import Testing
@testable import towerbird

struct MapFeaturesTests {
    private static let plus = brand(1, color: "#24B570", priority: 1)
    private static let orange = brand(2, color: "#F59E0B", priority: 2)
    private static let play = brand(3, color: "#8549CE", priority: 3)
    private static let mast = CLLocationCoordinate2D(latitude: 52.2297, longitude: 21.0122)

    private static let sharedSource = pin(
        1,
        at: mast,
        brands: [plus, orange],
        sectors: [
            MapSector(azimuth: .degrees(120), brand: plus),
            MapSector(azimuth: .degrees(120), brand: orange),
            MapSector(azimuth: .degrees(240), brand: plus),
            MapSector(azimuth: .omni, brand: orange),
        ]
    )

    private static let sectored = pin(
        1,
        at: CLLocationCoordinate2D(latitude: 52.1, longitude: 19.4),
        brands: [orange],
        sectors: [52, 170, 290].map { MapSector(azimuth: .degrees($0), brand: orange) }
    )
    private static let omni = pin(2, at: CLLocationCoordinate2D(latitude: 52.2, longitude: 19.5), brands: [play], sectors: [MapSector(azimuth: .omni, brand: play)])
    private static let bare = pin(3, at: CLLocationCoordinate2D(latitude: 52.3, longitude: 19.6), brands: [play], sectors: [])

    @Test func wedgesSplitSharedAzimuthsAndCloseEveryRing() {
        let built = MapFeatures.azimuths([Self.sharedSource], style: AzimuthStyle(spread: 60, length: 200, showsLabels: true))
        let features = built.wedges

        #expect(features.count { Self.kind(of: $0) == AzimuthKind.wedge } == 1)
        #expect(features.count { Self.kind(of: $0) == AzimuthKind.fill } == 2 + 1)
        #expect(features.count { Self.kind(of: $0) == AzimuthKind.outline } == 1 + 1)
        #expect(built.labels.map { Self.attribute(FeatureKey.label, of: $0) as? String } == ["120°", "240°", "360°"])
        let polygons = features.compactMap { $0 as? MLNPolygonFeature }
        #expect(!polygons.isEmpty)
        for polygon in polygons {
            let ring = Self.coordinates(of: polygon)
            #expect(ring.first?.latitude == ring.last?.latitude)
            #expect(ring.first?.longitude == ring.last?.longitude)
        }
    }

    @Test func zeroSpreadDrawsAlternatingDashes() {
        let built = MapFeatures.azimuths([Self.sharedSource], style: AzimuthStyle(spread: 0, length: 200, showsLabels: true))

        let directional = built.wedges.filter { Self.kind(of: $0) == AzimuthKind.outline && Self.attribute(FeatureKey.omni, of: $0) == nil }
        #expect(directional.count == 2 * 4 + 1)
        #expect(built.labels.map { Self.attribute(FeatureKey.label, of: $0) as? String } == ["360°"])
    }

    @Test func labelsAreLeftOutWhenTheyAreOff() {
        #expect(MapFeatures.azimuths([Self.sharedSource], style: AzimuthStyle(spread: 60, length: 200, showsLabels: false)).labels.isEmpty)
    }

    @Test func microwaveLinksShareEndpoints() throws {
        let a = CLLocationCoordinate2D(latitude: 50.0, longitude: 19.0)
        let b = CLLocationCoordinate2D(latitude: 50.1, longitude: 19.1)
        let c = CLLocationCoordinate2D(latitude: 50.2, longitude: 19.2)
        let groups = [
            MicrowaveLinkGroup(id: 1, a: a, b: b, licensee: nil, brand: Self.plus, directions: [], kind: .fdd, isExpired: false),
            MicrowaveLinkGroup(id: 2, a: b, b: c, licensee: nil, brand: nil, directions: [], kind: .fdd, isExpired: true),
        ]

        let features = MapFeatures.links(groups).shapes

        let lines = features.filter { Self.kind(of: $0) == LinkKind.line }
        #expect(lines.compactMap { Self.attribute(FeatureKey.id, of: $0) as? Int } == [1, 2])
        #expect(features.count { Self.kind(of: $0) == LinkKind.endpoint } == 3)
        let expired = try #require(lines.first { Self.attribute(FeatureKey.id, of: $0) as? Int == 2 })
        #expect(Self.attribute(FeatureKey.expired, of: expired) as? Int == 1)
        #expect(Self.attribute(FeatureKey.color, of: expired) as? String == "#3b82f6")
        let current = try #require(lines.first { Self.attribute(FeatureKey.id, of: $0) as? Int == 1 })
        #expect(Self.attribute(FeatureKey.expired, of: current) == nil)
        #expect(Self.attribute(FeatureKey.color, of: current) as? String == "#24b570")
    }

    @Test func everyPinIsDrawnAndOnlySectoredOnesGetWedgesOrARing() {
        let pins = MapFeatures.points([Self.sectored, Self.omni, Self.bare]).shape.shapes
        #expect(pins.compactMap(Self.id) == ["db-1", "db-2", "db-3"])

        let wedges = MapFeatures.azimuths([Self.sectored, Self.omni, Self.bare], style: AzimuthStyle(spread: 60, length: 200, showsLabels: false)).wedges
        let sectoredFeatures = wedges.filter { Self.id(of: $0) == "db-1" }
        #expect(sectoredFeatures.count { Self.kind(of: $0) == AzimuthKind.wedge && $0 is MLNPolygonFeature } == 3)
        #expect(!sectoredFeatures.contains { Self.kind(of: $0) == AzimuthKind.fill || Self.kind(of: $0) == AzimuthKind.outline })
        let rings = wedges.filter { Self.id(of: $0) == "db-2" && Self.kind(of: $0) == AzimuthKind.outline }
        #expect(rings.count == 1)
        #expect(rings.first is MLNPolylineFeature)
        #expect(!wedges.contains { Self.id(of: $0) == "db-3" })
    }

    @Test func zeroSpreadDrawsLinesFromThePin() {
        let wedges = MapFeatures.azimuths([Self.sectored, Self.omni, Self.bare], style: AzimuthStyle(spread: 0, length: 200, showsLabels: false)).wedges

        let lines = wedges.filter { Self.id(of: $0) == "db-1" }
        #expect(lines.count == 3)
        for line in lines {
            #expect(line is MLNPolylineFeature)
            let start = Self.coordinates(of: line).first
            #expect(abs((start?.longitude ?? 0) - Self.sectored.longitude) < 1e-6)
            #expect(abs((start?.latitude ?? 0) - Self.sectored.latitude) < 1e-6)
        }
    }

    @Test func aPinOfOneOperatorIsACircleAndASharedOneAPieOfItsColours() throws {
        let shared = Self.pin(4, at: Self.mast, brands: [Self.play, Self.plus, Self.play], sectors: [])

        let built = MapFeatures.points([Self.omni, shared])

        let circle = try #require(built.shape.shapes.first)
        #expect(Self.attribute(FeatureKey.image, of: circle) == nil)
        #expect(Self.attribute(FeatureKey.color, of: circle) as? String == "#8549ce")
        let pie = try #require(built.shape.shapes.last)
        let image = MarkerImage.pie(colors: [Self.plus.hex, Self.play.hex], ring: .standard)
        #expect(Self.attribute(FeatureKey.color, of: pie) == nil)
        #expect(Self.attribute(FeatureKey.image, of: pie) as? String == image.name)
        #expect(built.images == [image])
    }

    @Test func onlyARingOtherThanTheStandardOneIsWritten() throws {
        var inactive = Self.bare
        inactive.ring = try #require(MarkerRing.allCases.first { $0 != .standard })

        let circles = MapFeatures.points([Self.bare, inactive]).shape.shapes

        #expect(circles.map { Self.attribute(FeatureKey.ring, of: $0) as? String } == [nil, inactive.ring.rawValue])
    }

    @Test func theFocusedStationDrawsItsWedgesAndItsOmniRing() {
        let wedges = FocusedWedges(locationID: 1, latitude: 50.25, longitude: 19.05, brand: Self.orange, directions: [.degrees(60), .degrees(150), .omni])

        let built = MapFeatures.focus(wedges, style: AzimuthStyle(spread: 60, length: 200, showsLabels: true))
        let features = built.wedges

        #expect(features.count { Self.kind(of: $0) == AzimuthKind.wedge } == 2)
        #expect(features.count { Self.kind(of: $0) == AzimuthKind.outline && Self.attribute(FeatureKey.omni, of: $0) as? Int == 1 } == 1)
        #expect(features.allSatisfy { Self.id(of: $0) == MapSelection.location(1).featureID })
        #expect(built.labels.map { Self.attribute(FeatureKey.label, of: $0) as? String } == ["60°", "150°", "360°"])
    }

    @Test(arguments: [(nil, .selected), (7, .onChosenLocation)] as [(Int?, PlannedEMFFrameLook)])
    func aChosenFrameLeavesRoomForItsLocationsDot(locationID: Int?, look: PlannedEMFFrameLook) throws {
        let spot = PlannedEMFSpot(id: "a", latitude: 52.1, longitude: 21, locationID: locationID, entries: [], brands: [Self.orange])

        let built = MapFeatures.plannedEMF([spot], isDark: false)

        let frame = try #require(built.shape.shapes.first)
        let chosen = MarkerImage.frame(colors: [Self.orange.hex], look: look, isDark: false)
        #expect(Self.attribute(FeatureKey.selectedImage, of: frame) as? String == chosen.name)
        #expect(built.images.contains(chosen))
    }

    private static func brand(_ id: Int, color: String, priority: Int) -> OperatorBrand {
        OperatorBrand(
            Operator(id: id, countryCode: "PL", brandId: id, name: "Operator \(id)", shortCode: nil, sortPriority: priority, primaryPlmn: nil, conventions: nil, links: [], plmns: nil),
            brand: Brand(id: id, name: "Brand \(id)", color: color, logo: nil)
        )
    }

    private static func pin(_ id: Int, at coordinate: CLLocationCoordinate2D, brands: [OperatorBrand], sectors: [MapSector]) -> MapPin {
        MapPin(id: .location(id), latitude: coordinate.latitude, longitude: coordinate.longitude, brands: brands, title: "Location \(id)", heading: nil, countryCode: "PL", sectors: sectors)
    }

    private static func attribute(_ key: String, of shape: MLNShape) -> Any? {
        (shape as? MLNFeature)?.attribute(forKey: key)
    }

    private static func id(of shape: MLNShape) -> String? {
        (shape as? MLNFeature)?.identifier as? String
    }

    private static func kind(of shape: MLNShape) -> Int? {
        attribute(FeatureKey.kind, of: shape) as? Int
    }

    private static func coordinates(of shape: MLNShape) -> [CLLocationCoordinate2D] {
        guard let line = shape as? MLNMultiPoint else { return [] }
        let count = Int(line.pointCount)
        var result = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: count)
        line.getCoordinates(&result, range: NSRange(location: 0, length: count))
        return result
    }
}
