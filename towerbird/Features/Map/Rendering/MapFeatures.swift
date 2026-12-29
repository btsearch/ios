import CoreLocation
import MapLibre
import UIKit

enum MapFeatures {
    struct Built {
        let shape: MLNShapeCollectionFeature
        let images: Set<MarkerImage>
    }

    struct Azimuths {
        let wedges: [MLNShape]
        let labels: [MLNShape]

        var all: MLNShapeCollectionFeature { MLNShapeCollectionFeature(shapes: wedges + labels) }
    }

    private static let dashesPerColor = 4
    private static let omniRadius: Double = 25

    static var empty: MLNShapeCollectionFeature { MLNShapeCollectionFeature(shapes: []) }

    static func points(_ pins: [MapPin]) -> Built {
        var features: [MLNShape] = []
        features.reserveCapacity(pins.count)
        var pieNames = Memo(\MarkerImage.name)
        var hexes = Memo(UIColor.cssHex(_:))
        for pin in pins {
            let colors = pin.brands.markerColors
            var attributes: [String: Any] = [:]
            if colors.count > 1 {
                attributes[FeatureKey.image] = pieNames.value(for: .pie(colors: colors, ring: pin.ring))
            } else {
                attributes[FeatureKey.color] = hexes.value(for: colors[0])
                if pin.ring != .standard { attributes[FeatureKey.ring] = pin.ring.rawValue }
            }
            features.append(point(pin.coordinate, attributes, id: pin.id.featureID))
        }
        return Built(shape: MLNShapeCollectionFeature(shapes: features), images: Set(pieNames.keys))
    }

    static func selection(_ pin: MapPin?) -> Built {
        guard let pin else { return Built(shape: empty, images: []) }
        let image = MarkerImage.pie(colors: pin.brands.markerColors, ring: pin.ring)
        let feature = point(pin.coordinate, [FeatureKey.image: image.name], id: pin.id.featureID)
        return Built(shape: MLNShapeCollectionFeature(shapes: [feature]), images: [image])
    }

    static func azimuths(_ pins: [MapPin], style: AzimuthStyle) -> Azimuths {
        var writer = AzimuthWriter(style)
        for pin in pins where !pin.sectors.isEmpty {
            writer.pinID = pin.id.featureID
            for group in pin.sectors.groupedInOrder(by: \.azimuth) {
                var colors: [UInt32] = []
                for sector in group.elements where !colors.contains(sector.brand.hex) {
                    colors.append(sector.brand.hex)
                }
                writer.sector(pin.coordinate, azimuth: group.key, colors: colors)
            }
        }
        return Azimuths(wedges: writer.wedges, labels: writer.labels)
    }

    static func focus(_ wedges: FocusedWedges, style: AzimuthStyle) -> Azimuths {
        var writer = AzimuthWriter(style)
        writer.pinID = MapSelection.location(wedges.locationID).featureID
        let colors = [wedges.brand.hex]
        for azimuth in wedges.directions {
            writer.sector(wedges.coordinate, azimuth: azimuth, colors: colors)
        }
        return Azimuths(wedges: writer.wedges, labels: writer.labels)
    }

    static func measurements(_ saved: [SavedMeasurement], showsCircles: Bool) -> MLNShapeCollectionFeature {
        var features: [MLNShape] = []
        for reading in saved.map(\.reading) {
            if showsCircles {
                features.append(polygon(Geodesy.circle(center: reading.reference, radius: reading.meters), [FeatureKey.kind: MeasureKind.circle]))
            }
            features.append(polyline([reading.reference, reading.target], [FeatureKey.kind: MeasureKind.line]))
        }
        return MLNShapeCollectionFeature(shapes: features)
    }

    static func links(_ groups: [MicrowaveLinkGroup]) -> MLNShapeCollectionFeature {
        var features: [MLNShape] = []
        var endpoints: [MLNShape] = []
        var seen: Set<String> = []
        for group in groups {
            let color = group.color.cssHex
            var attributes: [String: Any] = [FeatureKey.kind: LinkKind.line, FeatureKey.id: group.id, FeatureKey.color: color]
            if group.isExpired { attributes[FeatureKey.expired] = 1 }
            features.append(polyline([group.a, group.b], attributes))
            for end in [group.a, group.b] where seen.insert(end.exactKey).inserted {
                endpoints.append(point(end, [FeatureKey.kind: LinkKind.endpoint, FeatureKey.color: color]))
            }
        }
        return MLNShapeCollectionFeature(shapes: features + endpoints)
    }

    static func plannedEMF(_ spots: [PlannedEMFSpot], isDark: Bool) -> Built {
        var features: [MLNShape] = []
        var names = Memo(\MarkerImage.name)
        for spot in spots {
            let colors = spot.brands.map(\.hex)
            let regular = MarkerImage.frame(colors: colors, look: .regular, isDark: isDark)
            let chosen = MarkerImage.frame(colors: colors, look: spot.locationID == nil ? .selected : .onChosenLocation, isDark: isDark)
            var attributes: [String: Any] = [FeatureKey.image: names.value(for: regular), FeatureKey.selectedImage: names.value(for: chosen)]
            attributes[FeatureKey.id] = spot.selection.featureID
            features.append(point(spot.coordinate, attributes, id: spot.selection.featureID))
        }
        return Built(shape: MLNShapeCollectionFeature(shapes: features), images: Set(names.keys))
    }

    static func estimatedSites(_ rings: [EstimatedRing]) -> Built {
        var features: [MLNShape] = []
        features.reserveCapacity(rings.count)
        var names = Memo(\MarkerImage.name)
        for ring in rings {
            let image = names.value(for: .estimatedRing(colors: ring.colors, isDashed: ring.isDashed))
            features.append(point(ring.coordinate, [FeatureKey.image: image], id: ring.selection.featureID))
        }
        return Built(shape: MLNShapeCollectionFeature(shapes: features), images: Set(names.keys))
    }

    static func estimatedCircle(_ circle: EstimatedCircle?) -> MLNShapeCollectionFeature {
        guard let circle else { return empty }
        let ring = Geodesy.circle(center: circle.coordinate, radius: circle.radiusMeters)
        return MLNShapeCollectionFeature(shapes: [polygon(ring, [FeatureKey.color: UIColor.cssHex(circle.color)])])
    }

    private struct Memo<Key: Hashable, Value> {
        private var values: [Key: Value] = [:]
        private let make: (Key) -> Value

        init(_ make: @escaping (Key) -> Value) {
            self.make = make
        }

        var keys: Dictionary<Key, Value>.Keys { values.keys }

        mutating func value(for key: Key) -> Value {
            if let value = values[key] { return value }
            let value = make(key)
            values[key] = value
            return value
        }
    }

    static func point(_ coordinate: CLLocationCoordinate2D, _ attributes: [String: Any], id: String? = nil) -> MLNPointFeature {
        let feature = MLNPointFeature()
        feature.identifier = id
        feature.coordinate = coordinate
        feature.attributes = attributes
        return feature
    }

    static func polyline(_ coordinates: [CLLocationCoordinate2D], _ attributes: [String: Any]) -> MLNPolylineFeature {
        let feature = MLNPolylineFeature(coordinates: coordinates, count: UInt(coordinates.count))
        feature.attributes = attributes
        return feature
    }

    static func polygon(_ coordinates: [CLLocationCoordinate2D], _ attributes: [String: Any]) -> MLNPolygonFeature {
        var ring = coordinates
        if let first = ring.first, let last = ring.last, !first.isSame(as: last) {
            ring.append(first)
        }
        let feature = MLNPolygonFeature(coordinates: ring, count: UInt(ring.count))
        feature.attributes = attributes
        return feature
    }

    private struct AzimuthWriter {
        let length: Double
        let half: Double
        let showsLabels: Bool
        var pinID: String?
        private(set) var wedges: [MLNShape] = []
        private(set) var labels: [MLNShape] = []
        private var hexes = Memo(UIColor.cssHex(_:))

        init(_ style: AzimuthStyle) {
            length = style.length
            half = style.spread / 2
            showsLabels = style.showsLabels
        }

        mutating func sector(_ mast: CLLocationCoordinate2D, azimuth: Azimuth, colors: [UInt32]) {
            if let degrees = azimuth.degrees {
                directional(mast, azimuth: degrees, colors: colors)
            } else {
                omni(mast, colors: colors)
            }
        }

        private mutating func directional(_ mast: CLLocationCoordinate2D, azimuth: Int, colors: [UInt32]) {
            if half <= 0 {
                line(mast, azimuth: azimuth, colors: colors)
            } else {
                wedge(mast, azimuth: azimuth, colors: colors)
            }
        }

        private mutating func wedge(_ mast: CLLocationCoordinate2D, azimuth: Int, colors: [UInt32]) {
            let start = Double(azimuth) - half
            let end = Double(azimuth) + half
            let kind = colors.count == 1 ? AzimuthKind.wedge : AzimuthKind.outline
            polygon(Geodesy.wedge(center: mast, radius: length, from: start, to: end), [FeatureKey.kind: kind, FeatureKey.color: hexes.value(for: colors[0])])
            if colors.count > 1 { slices(mast, from: start, to: end, radius: length, colors: colors) }
            let position = Geodesy.destination(from: mast, distance: length * AzimuthLabelStyle.positionAlongWedge, bearing: Double(azimuth))
            label(at: position, azimuth: .degrees(azimuth))
        }

        private mutating func line(_ mast: CLLocationCoordinate2D, azimuth: Int, colors: [UInt32]) {
            let segments = colors.count == 1 ? 1 : colors.count * dashesPerColor
            for index in 0..<segments {
                let from = Geodesy.destination(from: mast, distance: length * Double(index) / Double(segments), bearing: Double(azimuth))
                let to = Geodesy.destination(from: mast, distance: length * Double(index + 1) / Double(segments), bearing: Double(azimuth))
                let color = hexes.value(for: colors[index % colors.count])
                polyline([from, to], [FeatureKey.kind: AzimuthKind.outline, FeatureKey.color: color])
            }
        }

        private mutating func omni(_ mast: CLLocationCoordinate2D, colors: [UInt32]) {
            let circle = Geodesy.arc(center: mast, radius: MapFeatures.omniRadius, from: 0, to: 360)
            let color = hexes.value(for: colors[0])
            polyline(circle, [FeatureKey.kind: AzimuthKind.outline, FeatureKey.color: color, FeatureKey.omni: 1])
            if colors.count == 1 {
                polygon(circle, [FeatureKey.kind: AzimuthKind.fill, FeatureKey.color: color])
            } else {
                slices(mast, from: 0, to: 360, radius: MapFeatures.omniRadius, colors: colors)
            }
            label(at: mast, azimuth: .omni)
        }

        private mutating func slices(_ mast: CLLocationCoordinate2D, from start: Double, to end: Double, radius: Double, colors: [UInt32]) {
            let slice = (end - start) / Double(colors.count)
            for (index, color) in colors.enumerated() {
                let sector = Geodesy.wedge(center: mast, radius: radius, from: start + Double(index) * slice, to: start + Double(index + 1) * slice)
                polygon(sector, [FeatureKey.kind: AzimuthKind.fill, FeatureKey.color: hexes.value(for: color)])
            }
        }

        private mutating func label(at position: CLLocationCoordinate2D, azimuth: Azimuth) {
            guard showsLabels else { return }
            var attributes: [String: Any] = [FeatureKey.label: azimuth.degreesLabel]
            attributes[FeatureKey.id] = pinID
            if azimuth == .omni { attributes[FeatureKey.omni] = 1 }
            labels.append(MapFeatures.point(position, attributes))
        }

        private mutating func polyline(_ coordinates: [CLLocationCoordinate2D], _ attributes: [String: Any]) {
            let line = MapFeatures.polyline(coordinates, attributes)
            line.identifier = pinID
            wedges.append(line)
        }

        private mutating func polygon(_ coordinates: [CLLocationCoordinate2D], _ attributes: [String: Any]) {
            let area = MapFeatures.polygon(coordinates, attributes)
            area.identifier = pinID
            wedges.append(area)
        }
    }
}
