import MapLibre
import UIKit

@MainActor
final class CoverageDrawing {
    private static let touchSlop: CGFloat = 4

    private let style: MLNStyle
    private let basemap: MapBasemap
    private let shapesBelow: MLNStyleLayer
    private let labelsBelow: MLNStyleLayer
    private var shown: CoverageLayer?
    private var shapeLayers: CoverageShapeLayers?
    private var built: MapFeatures.Coverage?
    private lazy var squares = VectorTileFill<CoverageSquares>(
        style: style, below: { [unowned self] in shapeLayers?.lowest ?? shapesBelow },
        sourceID: "bts-measured-coverage", layerID: "bts-measured-coverage-fill", sourceLayer: "coverage"
    ) { fill, squares, isDark in
        fill.fillColor = NSExpression(mglJSONObject: CoveragePaint.fillColor(squares, isDark: isDark))
        fill.fillOpacity = NSExpression(forConstantValue: CoveragePaint.opacity(squares))
    }

    init(style: MLNStyle, basemap: MapBasemap, shapesBelow: MLNStyleLayer, labelsBelow: MLNStyleLayer) {
        self.style = style
        self.basemap = basemap
        self.shapesBelow = shapesBelow
        self.labelsBelow = labelsBelow
    }

    func show(_ layer: CoverageLayer?) {
        guard layer != shown else { return }
        let previous = shown
        shown = layer
        guard let layer else {
            squares.show(nil, isDark: basemap.isDark)
            shapeLayers?.remove(from: style)
            shapeLayers = nil
            built = nil
            return
        }
        let isNew = shapeLayers == nil
        let drawn = shapeLayers ?? CoverageShapeLayers(style: style, basemap: basemap, shapesBelow: shapesBelow, labelsBelow: labelsBelow)
        shapeLayers = drawn
        if isNew || layer.pickedCellID != previous?.pickedCellID { drawn.setPicked(layer.pickedCellID) }
        if isNew || layer.shapes != previous?.shapes {
            let built = MapFeatures.coverage(layer.shapes, isDark: basemap.isDark)
            self.built = built
            drawn.source.shape = built.shape
        }
        squares.show(layer.squares, isDark: basemap.isDark)
    }

    func cellID(at point: CGPoint, in mapView: MLNMapView) -> Int? {
        guard let shapeLayers, let built, shown?.pickedCellID == nil else { return nil }
        return cellIDs(at: point, on: shapeLayers.label, in: mapView).first
            ?? built.smallestCell(among: cellIDs(at: point, on: shapeLayers.fill, in: mapView))
    }

    private func cellIDs(at point: CGPoint, on layer: MLNStyleLayer, in mapView: MLNMapView) -> [Int] {
        let touched = mapView.visibleFeatures(at: point, styleLayerIdentifiers: [layer.identifier])
        let near = CGRect(origin: point, size: .zero).insetBy(dx: -Self.touchSlop, dy: -Self.touchSlop)
        let features = touched.isEmpty ? mapView.visibleFeatures(in: near, styleLayerIdentifiers: [layer.identifier]) : touched
        return features.compactMap { $0.attribute(forKey: FeatureKey.id) as? Int }
    }
}

@MainActor
private final class CoverageShapeLayers {
    private static let outlineOpacity = 0.7
    private static let outlineFillOpacity = 0.08
    private static let wedgeFillOpacity = 0.24
    private static let edgeWidth = 1.75
    private static let labelMinZoom: Float = 11
    private static let rowHeight = 1.2
    private static let maxHalfRows = 20

    let source = MLNShapeSource(identifier: "bts-coverage-shapes", shape: nil, options: nil)
    let fill: MLNFillStyleLayer
    let label: MLNSymbolStyleLayer
    private let line: MLNLineStyleLayer
    private let edges: [(kind: Int, layer: MLNLineStyleLayer)]
    private let ink: UInt32

    var lowest: MLNStyleLayer { fill }

    private static let isWedge: [Any] = ["==", ["get", FeatureKey.kind], CoverageKind.wedge]

    init(style: MLNStyle, basemap: MapBasemap, shapesBelow: MLNStyleLayer, labelsBelow: MLNStyleLayer) {
        let ink = CoveragePalette.outline(isDark: basemap.isDark)
        self.ink = ink
        style.addSource(source)

        fill = MLNFillStyleLayer(identifier: "bts-coverage-fill", source: source)
        fill.fillOpacity = NSExpression(mglJSONObject: ["case", Self.isWedge, Self.wedgeFillOpacity, Self.outlineFillOpacity] as [Any])

        line = MLNLineStyleLayer(identifier: "bts-coverage-line", source: source)
        line.lineWidth = NSExpression(forConstantValue: 1)
        line.lineOpacity = NSExpression(forConstantValue: Self.outlineOpacity)
        line.lineJoin = NSExpression(forConstantValue: "round")

        let edgeLayers: [(kind: MeasuredCell.Edge.Kind, id: String)] = [
            (.handedOver, "bts-coverage-handed-over"),
            (.faded, "bts-coverage-faded"),
            (.otherLayer, "bts-coverage-other-layer"),
        ]
        edges = edgeLayers.compactMap { [source] edge -> (kind: Int, layer: MLNLineStyleLayer)? in
            guard let kind = edge.kind.coverageKind else { return nil }
            let layer = MLNLineStyleLayer(identifier: edge.id, source: source)
            layer.lineColor = NSExpression(forConstantValue: UIColor(hex: ink))
            layer.lineWidth = NSExpression(forConstantValue: Self.edgeWidth)
            layer.lineCap = NSExpression(forConstantValue: "round")
            layer.lineJoin = NSExpression(forConstantValue: "round")
            if let dashes = edge.kind.dashPattern { layer.lineDashPattern = NSExpression(forConstantValue: dashes) }
            return (kind, layer)
        }

        label = MLNSymbolStyleLayer(identifier: "bts-coverage-label", source: source)
        label.text = NSExpression(forKeyPath: FeatureKey.label)
        label.textFontNames = NSExpression(forConstantValue: basemap.boldLabelFonts)
        label.textFontSize = NSExpression(forConstantValue: 13)
        label.textAllowsOverlap = NSExpression(forConstantValue: true)
        label.textIgnoresPlacement = NSExpression(forConstantValue: true)
        label.textColor = NSExpression(forConstantValue: UIColor(hex: ink))
        label.textHaloColor = NSExpression(forConstantValue: UIColor(hex: CoveragePalette.outline(isDark: !basemap.isDark)).withAlphaComponent(0.9))
        label.textHaloWidth = NSExpression(forConstantValue: 2)
        label.textOffset = Self.rowOffset
        label.minimumZoomLevel = Self.labelMinZoom

        for layer in [fill, line] + edges.map(\.layer) { style.insertLayer(layer, below: shapesBelow) }
        style.insertLayer(label, below: labelsBelow)
    }

    func remove(from style: MLNStyle) {
        for layer in [fill, line, label] + edges.map(\.layer) { style.removeLayer(layer) }
        style.removeSource(source)
    }

    func setPicked(_ cellID: Int?) {
        let color = cellID == nil ? MapStyleLayers.featureColor : NSExpression(mglJSONObject: [
            "case", Self.isWedge, ["to-color", ["get", FeatureKey.color]], MapLibreColor.rgba(ink),
        ] as [Any])
        fill.fillColor = color
        line.lineColor = color
        let outlines = NSPredicate(format: "%K IN %@", FeatureKey.kind, [CoverageKind.outline, CoverageKind.wedge] as NSArray)
        fill.predicate = cellID == nil ? outlines : Self.only(MapStyleLayers.equals(FeatureKey.kind, CoverageKind.wedge), of: cellID)
        line.predicate = Self.only(outlines, of: cellID)
        label.predicate = MapStyleLayers.equals(FeatureKey.kind, CoverageKind.label)
        label.isVisible = cellID == nil
        for edge in edges {
            edge.layer.isVisible = cellID != nil
            edge.layer.predicate = Self.only(MapStyleLayers.equals(FeatureKey.kind, edge.kind), of: cellID)
        }
    }

    private static func only(_ kinds: NSPredicate, of cellID: Int?) -> NSPredicate {
        guard let cellID else { return kinds }
        return NSCompoundPredicate(andPredicateWithSubpredicates: [kinds, MapStyleLayers.equals(FeatureKey.id, cellID)])
    }

    private static var rowOffset: NSExpression {
        let most = Double(maxHalfRows) * rowHeight / 2
        return NSExpression(mglJSONObject: [
            "interpolate", ["linear"], ["get", FeatureKey.halfRows],
            -maxHalfRows, ["literal", [0, -most]],
            maxHalfRows, ["literal", [0, most]],
        ] as [Any])
    }
}
