import CoreLocation
import MapLibre

struct CoverageShapes: Equatable, Positioned {
    let cells: [CoverageCell]
    let latitude: Double
    let longitude: Double
    let operatorColor: UInt32
    let wedgeMeters: Double
}

enum CoverageKind {
    static let outline = 0
    static let wedge = 1
    static let handedOver = 2
    static let faded = 3
    static let otherLayer = 4
    static let label = 5
}

extension MapFeatures {
    struct Coverage {
        let shape: MLNShapeCollectionFeature
        let areas: [Int: Double]

        func smallestCell(among ids: [Int]) -> Int? {
            ids.compactMap { id in areas[id].map { (id: id, area: $0) } }.min { $0.area < $1.area }?.id
        }
    }

    private static let labelReachShare = 0.45

    static func coverage(_ shapes: CoverageShapes, isDark: Bool) -> Coverage {
        var features: [MLNShape] = []
        var areas: [Int: Double] = [:]
        let cells = shapes.cells.uniqued(by: \.id)
        for cell in cells {
            let color = UIColor.cssHex(CoveragePalette.direction(cell.colorIndex, isDark: isDark))
            let rings = (cell.measured.footprint?.coordinates ?? []).map { $0.map(\.coordinate) }
            if let outer = rings.first {
                areas[cell.id] = area(of: outer)
                features.append(polygon(rings: rings, attributes(CoverageKind.outline, of: cell, color: color)))
            } else if let wedge = cell.wedge(around: shapes.coordinate, meters: shapes.wedgeMeters) {
                features.append(polygon(wedge, attributes(CoverageKind.wedge, of: cell, color: UIColor.cssHex(shapes.operatorColor))))
            }
            features += edges(of: cell)
        }
        return Coverage(shape: MLNShapeCollectionFeature(shapes: features + labels(cells, around: shapes.coordinate)), areas: areas)
    }

    private static func edges(of cell: CoverageCell) -> [MLNShape] {
        (cell.measured.edges ?? []).flatMap { edge -> [MLNShape] in
            guard let kind = edge.kind.coverageKind else { return [] }
            return edge.geometry.coordinates.map { polyline($0.map(\.coordinate), attributes(kind, of: cell)) }
        }
    }

    private static func labels(_ cells: [CoverageCell], around station: CLLocationCoordinate2D) -> [MLNShape] {
        let measured = cells.compactMap { cell in cell.measured.geometry.map { (cell: cell, geometry: $0) } }
        let directions = CoverageDirections.directionIndexes(of: measured.map(\.geometry.bearingDegrees))
        return zip(measured, directions).groupedInOrder(by: \.1).flatMap { _, group -> [MLNShape] in
            let reach = group.map(\.0.geometry.reachMeters).min() ?? 0
            let place = Geodesy.destination(from: station, distance: Double(reach) * labelReachShare, bearing: group[0].0.geometry.bearingDegrees)
            return group.enumerated().map { row, member in
                var label = attributes(CoverageKind.label, of: member.0.cell)
                label[FeatureKey.label] = member.0.cell.mapLabel
                label[FeatureKey.halfRows] = 2 * row - (group.count - 1)
                return point(place, label)
            }
        }
    }

    private static func attributes(_ kind: Int, of cell: CoverageCell, color: String? = nil) -> [String: Any] {
        var attributes: [String: Any] = [FeatureKey.kind: kind, FeatureKey.id: cell.id]
        attributes[FeatureKey.color] = color
        return attributes
    }

    private static func polygon(rings: [[CLLocationCoordinate2D]], _ attributes: [String: Any]) -> MLNPolygonFeature {
        let holes = rings.dropFirst().map { MLNPolygon(coordinates: $0, count: UInt($0.count)) }
        let feature = MLNPolygonFeature(coordinates: rings[0], count: UInt(rings[0].count), interiorPolygons: holes)
        feature.attributes = attributes
        return feature
    }

    // In square degrees, only good for comparing outlines of one place
    private static func area(of ring: [CLLocationCoordinate2D]) -> Double {
        abs(zip(ring, ring.dropFirst()).reduce(0) { $0 + $1.0.longitude * $1.1.latitude - $1.1.longitude * $1.0.latitude }) / 2
    }
}

extension CoverageCell {
    private static let wedgeHalfDegrees = 30.0

    func outline(around station: CLLocationCoordinate2D, wedgeMeters: Double) -> [CLLocationCoordinate2D] {
        measured.footprint?.coordinates.first?.map(\.coordinate) ?? wedge(around: station, meters: wedgeMeters) ?? []
    }

    func wedge(around station: CLLocationCoordinate2D, meters: Double) -> [CLLocationCoordinate2D]? {
        guard !isDrawable, let azimuth = azimuth?.degrees else { return nil }
        let half = Self.wedgeHalfDegrees
        return Geodesy.wedge(center: station, radius: meters, from: Double(azimuth) - half, to: Double(azimuth) + half)
    }
}

extension MeasuredCell.Edge.Kind {
    var coverageKind: Int? {
        switch self {
        case .handedOver: CoverageKind.handedOver
        case .faded: CoverageKind.faded
        case .otherLayer: CoverageKind.otherLayer
        case .unmeasured, .other: nil
        }
    }

    var dashPattern: [Double]? {
        switch self {
        case .faded: [3.5, 2.5]
        case .otherLayer: [0.05, 2.5]
        case .handedOver, .unmeasured, .other: nil
        }
    }
}
