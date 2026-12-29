import MapLibre
import UIKit

@MainActor
final class MapStyleLayers {
    private enum SourceID {
        static let points = "bts-points"
        static let selection = "bts-selection"
        static let azimuths = "bts-azimuths"
        static let azimuthLabels = "bts-azimuth-labels"
        static let links = "bts-microwave-links"
        static let plannedEMF = "bts-planned-emf"
        static let focus = "bts-azimuth-focus"
        static let measurements = "bts-measure"
        static let estimatedSites = "bts-estimated-sites"
        static let estimatedCircle = "bts-estimated-circle"
        static let loneMarker = "bts-lone-marker"
    }

    private enum LayerID {
        static let azimuthPrefix = "bts-azimuth"
        static let focusPrefix = "bts-azimuth-focus"
        static let linkLine = "bts-microwave-link"
        static let linkLineExpired = "bts-microwave-link-expired"
        static let linkSelected = "bts-microwave-link-selected"
        static let linkEndpoints = "bts-microwave-link-endpoints"
        static let measureCircleFill = "bts-measure-circle-fill"
        static let measureCircleOutline = "bts-measure-circle-outline"
        static let measureLine = "bts-measure-line"
        static let estimatedSites = "bts-estimated-sites"
        static let estimatedCircleFill = "bts-estimated-circle-fill"
        static let estimatedCircleOutline = "bts-estimated-circle-outline"
        static let pointsCircle = "bts-points-circle"
        static let pointsPie = "bts-points-pie"
        static let plannedEMF = "bts-planned-emf"
        static let plannedEMFSelected = "bts-planned-emf-selected"
        static let loneMarker = "bts-lone-marker"
        static let selectionHalo = "bts-selection-halo"
        static let selectionMarker = "bts-selection-marker"
    }

    static let pointLayerIDs: Set<String> = [LayerID.pointsCircle, LayerID.pointsPie, LayerID.selectionMarker]
    static let lonePointLayerIDs: Set<String> = [LayerID.loneMarker, LayerID.selectionMarker]
    static let plannedEMFLayerIDs: Set<String> = [LayerID.plannedEMF, LayerID.plannedEMFSelected]
    static let estimatedSiteLayerIDs: Set<String> = [LayerID.estimatedSites]

    let points: MLNShapeSource
    let selection: MLNShapeSource
    private let azimuths: MLNShapeSource
    private let azimuthLabels: MLNShapeSource
    let links: MLNShapeSource
    let plannedEMF: MLNShapeSource
    private let focus: MLNShapeSource
    let measurements: MLNShapeSource
    let estimatedSites: MLNShapeSource
    let estimatedCircle: MLNShapeSource
    let trails: VectorTileFill<TrailsLayer>
    let coverage: CoverageDrawing

    private let azimuthLayers: AzimuthLayers
    private let focusLayers: AzimuthLayers
    private let linkLine: MLNLineStyleLayer
    private let linkLineExpired: MLNLineStyleLayer
    private let linkSelected: MLNLineStyleLayer
    private let linkEndpoints: MLNCircleStyleLayer
    private let plannedEMFFrames: MLNSymbolStyleLayer
    private let plannedEMFSelected: MLNSymbolStyleLayer
    private let estimatedRings: MLNSymbolStyleLayer
    private let pointCircles: MLNCircleStyleLayer
    private let pointPies: MLNSymbolStyleLayer
    private let selectionHalo: MLNCircleStyleLayer
    private let style: MLNStyle
    private var loneMarker: (source: MLNShapeSource, layer: MLNSymbolStyleLayer)?
    private var filledSources: Set<String> = []
    private var handover = FocusHandover<MLNShape>()
    private var focusSwap: Task<Void, Never>?
    private(set) var focusedID: String?

    private static let compactZoom = 9.0
    private static let fullZoom = 10.5
    private static let frameScale = 26.0 / 30.0
    private static let compactFrameScale = 24.0 / 30.0
    private static let compactRingScale = 0.7
    private static let noLink = -1
    private static let noSpot = ""
    // MapLibre takes 0.3 s to place new labels
    private static let labelPlacement = Duration.milliseconds(400)
    // New wedges take a few frames, and swapping sooner leaves neither drawn
    private static let wedgeLayout = Duration.milliseconds(100)

    init(style: MLNStyle, basemap: MapBasemap, tint: UIColor, staleFocusID: String?) {
        self.style = style
        style.transition = MLNTransitionMake(0, 0)
        func source(_ id: String) -> MLNShapeSource {
            let source = MLNShapeSource(identifier: id, shape: nil, options: nil)
            style.addSource(source)
            return source
        }
        points = source(SourceID.points)
        selection = source(SourceID.selection)
        azimuths = source(SourceID.azimuths)
        azimuthLabels = source(SourceID.azimuthLabels)
        links = source(SourceID.links)
        plannedEMF = source(SourceID.plannedEMF)
        focus = source(SourceID.focus)
        measurements = source(SourceID.measurements)
        estimatedSites = source(SourceID.estimatedSites)
        estimatedCircle = source(SourceID.estimatedCircle)

        azimuthLayers = AzimuthLayers(prefix: LayerID.azimuthPrefix, source: azimuths, labels: azimuthLabels, basemap: basemap, isFocus: false)
        focusLayers = AzimuthLayers(prefix: LayerID.focusPrefix, source: focus, labels: focus, basemap: basemap, isFocus: true)
        (linkLine, linkLineExpired, linkSelected, linkEndpoints) = Self.linkLayers(of: links)
        estimatedRings = Self.estimatedRingLayer(of: estimatedSites)
        (pointCircles, pointPies) = Self.pointLayers(of: points)
        (plannedEMFFrames, plannedEMFSelected) = Self.plannedEMFLayers(of: plannedEMF)
        let measure = Self.measureLayers(of: measurements)
        let circle = Self.estimatedCircleLayers(of: estimatedCircle)
        let chosen = Self.selectionLayers(of: selection, tint: tint)
        selectionHalo = chosen.halo

        let ordered: [MLNStyleLayer] = [
            circle.fill, circle.outline,
            azimuthLayers.fill, azimuthLayers.outline,
            linkLine, linkLineExpired, linkSelected, linkEndpoints,
            focusLayers.fill, focusLayers.outline,
            measure.fill, measure.outline, measure.line,
            azimuthLayers.label, focusLayers.label,
            estimatedRings,
            pointCircles, pointPies,
            plannedEMFFrames, plannedEMFSelected,
            chosen.halo, chosen.marker,
        ]
        for layer in ordered { style.addLayer(layer) }
        trails = TrailsTiles.fill(style: style, below: circle.fill)
        coverage = CoverageDrawing(style: style, basemap: basemap, shapesBelow: circle.fill, labelsBelow: estimatedRings)
        setLineMode(false)
        setSelectedLinks([])
        setSelectedEMF([])
        // MapLibre keeps the old style's states, and a queued reset would wipe a newer one
        if let staleFocusID { setFocused(staleFocusID, false) }
    }

    private static func linkLayers(of source: MLNShapeSource) -> (line: MLNLineStyleLayer, expired: MLNLineStyleLayer, selected: MLNLineStyleLayer, endpoints: MLNCircleStyleLayer) {
        let width = byZoom([(10, 1.5), (14, 3), (18, 5)])
        let opacity = byZoom([(10, 0.4), (13, 0.8)])
        let isLink = equals(FeatureKey.kind, LinkKind.line)
        let isExpired = has(FeatureKey.expired)
        let line = MLNLineStyleLayer(identifier: LayerID.linkLine, source: source)
        line.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [isLink, NSCompoundPredicate(notPredicateWithSubpredicate: isExpired)])
        line.lineColor = featureColor
        line.lineWidth = width
        line.lineOpacity = opacity

        let expired = MLNLineStyleLayer(identifier: LayerID.linkLineExpired, source: source)
        expired.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [isLink, isExpired])
        expired.lineColor = featureColor
        expired.lineWidth = width
        expired.lineOpacity = opacity
        expired.lineDashPattern = NSExpression(forConstantValue: [4, 3])

        let selected = MLNLineStyleLayer(identifier: LayerID.linkSelected, source: source)
        selected.lineColor = featureColor
        selected.lineWidth = byZoom([(10, 4.5), (14, 6), (18, 8)])

        let endpoints = MLNCircleStyleLayer(identifier: LayerID.linkEndpoints, source: source)
        endpoints.predicate = equals(FeatureKey.kind, LinkKind.endpoint)
        endpoints.circleColor = featureColor
        endpoints.circleRadius = byZoom([(10, 3), (14, 4)])
        endpoints.circleStrokeWidth = NSExpression(forConstantValue: 1)
        endpoints.circleStrokeColor = NSExpression(forConstantValue: UIColor.white)

        return (line, expired, selected, endpoints)
    }

    private static func measureLayers(of source: MLNShapeSource) -> (fill: MLNFillStyleLayer, outline: MLNLineStyleLayer, line: MLNLineStyleLayer) {
        let amber = NSExpression(forConstantValue: MeasureStyle.color)
        let isMeasureCircle = equals(FeatureKey.kind, MeasureKind.circle)
        let fill = MLNFillStyleLayer(identifier: LayerID.measureCircleFill, source: source)
        fill.predicate = isMeasureCircle
        fill.fillColor = amber
        fill.fillOpacity = NSExpression(forConstantValue: 0.12)

        let outline = MLNLineStyleLayer(identifier: LayerID.measureCircleOutline, source: source)
        outline.predicate = isMeasureCircle
        outline.lineColor = amber
        outline.lineWidth = NSExpression(forConstantValue: 2)

        let line = MLNLineStyleLayer(identifier: LayerID.measureLine, source: source)
        line.predicate = equals(FeatureKey.kind, MeasureKind.line)
        line.lineColor = amber
        line.lineWidth = NSExpression(forConstantValue: 2.5)
        line.lineCap = NSExpression(forConstantValue: "round")

        return (fill, outline, line)
    }

    private static func estimatedCircleLayers(of source: MLNShapeSource) -> (fill: MLNFillStyleLayer, outline: MLNLineStyleLayer) {
        let fill = MLNFillStyleLayer(identifier: LayerID.estimatedCircleFill, source: source)
        fill.fillColor = featureColor
        fill.fillOpacity = NSExpression(forConstantValue: 0.1)

        let outline = MLNLineStyleLayer(identifier: LayerID.estimatedCircleOutline, source: source)
        outline.lineColor = featureColor
        outline.lineWidth = NSExpression(forConstantValue: 1.5)
        outline.lineOpacity = NSExpression(forConstantValue: 0.7)

        return (fill, outline)
    }

    private static func estimatedRingLayer(of source: MLNShapeSource) -> MLNSymbolStyleLayer {
        let rings = MLNSymbolStyleLayer(identifier: LayerID.estimatedSites, source: source)
        rings.iconImageName = NSExpression(forKeyPath: FeatureKey.image)
        rings.iconScale = byZoom([(compactZoom, compactRingScale), (fullZoom, 1)])
        rings.overlapFreely()
        return rings
    }

    private static func pointLayers(of source: MLNShapeSource) -> (circles: MLNCircleStyleLayer, pies: MLNSymbolStyleLayer) {
        let circles = MLNCircleStyleLayer(identifier: LayerID.pointsCircle, source: source)
        circles.predicate = has(FeatureKey.color)
        circles.circleColor = featureColor
        circles.circleRadius = byZoom([(compactZoom, 4), (fullZoom, 7)])
        circles.circleStrokeWidth = byZoom([(compactZoom, 1.5), (fullZoom, 2)])
        let ringColors: [Any] = MarkerRing.allCases.flatMap { [$0.rawValue, $0.color.cssHex] as [Any] }
        circles.circleStrokeColor = NSExpression(mglJSONObject: ["to-color", ["match", ["get", FeatureKey.ring]] + ringColors + [MarkerRing.standard.color.cssHex]])

        let pies = MLNSymbolStyleLayer(identifier: LayerID.pointsPie, source: source)
        pies.predicate = has(FeatureKey.image)
        pies.iconImageName = NSExpression(forKeyPath: FeatureKey.image)
        pies.iconScale = byZoom([(compactZoom, 0.32), (fullZoom, 0.5)])
        pies.overlapFreely()

        return (circles, pies)
    }

    private static func plannedEMFLayers(of source: MLNShapeSource) -> (frames: MLNSymbolStyleLayer, selected: MLNSymbolStyleLayer) {
        let frames = MLNSymbolStyleLayer(identifier: LayerID.plannedEMF, source: source)
        frames.iconImageName = NSExpression(forKeyPath: FeatureKey.image)
        frames.iconScale = byZoom([(compactZoom, compactFrameScale), (fullZoom, frameScale)])
        frames.overlapFreely()

        let selected = MLNSymbolStyleLayer(identifier: LayerID.plannedEMFSelected, source: source)
        selected.iconImageName = NSExpression(forKeyPath: FeatureKey.selectedImage)
        selected.overlapFreely()

        return (frames, selected)
    }

    private static func selectionLayers(of source: MLNShapeSource, tint: UIColor) -> (halo: MLNCircleStyleLayer, marker: MLNSymbolStyleLayer) {
        let halo = MLNCircleStyleLayer(identifier: LayerID.selectionHalo, source: source)
        halo.circleColor = NSExpression(forConstantValue: tint)
        halo.circleOpacity = NSExpression(forConstantValue: 0.25)
        halo.circleRadius = NSExpression(forConstantValue: 20)

        let marker = MLNSymbolStyleLayer(identifier: LayerID.selectionMarker, source: source)
        marker.iconImageName = NSExpression(forKeyPath: FeatureKey.image)
        marker.iconScale = NSExpression(forConstantValue: 0.8)
        marker.overlapFreely()

        return (halo, marker)
    }

    private func styleLayers(of layer: MapLayer) -> [MLNStyleLayer] {
        switch layer {
        case .azimuths: azimuthLayers.all
        case .microwaveLinks: [linkLine, linkLineExpired, linkSelected, linkEndpoints]
        case .plannedEMF: [plannedEMFFrames, plannedEMFSelected]
        }
    }

    // The minimum zoom also hides a layer mid-gesture, before the store hears of it
    func setDrawn(_ drawn: Set<MapLayer>, prefs: MapLayerPreferences) {
        for layer in MapLayer.allCases {
            let isVisible = drawn.contains(layer)
            let minimumZoom = Float(prefs[keyPath: layer.minZoom])
            for styleLayer in styleLayers(of: layer) {
                if styleLayer.isVisible != isVisible { styleLayer.isVisible = isVisible }
                if styleLayer.minimumZoomLevel != minimumZoom { styleLayer.minimumZoomLevel = minimumZoom }
            }
        }
    }

    func assign(_ shape: MLNShapeCollectionFeature, to source: MLNShapeSource) {
        if shape.shapes.isEmpty {
            guard filledSources.remove(source.identifier) != nil else { return }
        } else {
            filledSources.insert(source.identifier)
        }
        source.shape = shape
    }

    func setLineMode(_ enabled: Bool) {
        azimuthLayers.setLineMode(enabled)
        focusLayers.setLineMode(enabled)
    }

    func assignAzimuths(_ built: MapFeatures.Azimuths) {
        assign(MLNShapeCollectionFeature(shapes: built.wedges), to: azimuths)
        assign(MLNShapeCollectionFeature(shapes: built.labels), to: azimuthLabels)
    }

    func setFocus(_ built: MapFeatures.Azimuths, on id: String?) {
        let shape = built.all
        handover.show(shape.shapes, of: id)
        focusSwap?.cancel()
        guard handover.isPending else {
            assign(shape, to: focus)
            return
        }
        assign(MLNShapeCollectionFeature(shapes: shape.shapes + handover.leaving), to: focus)
        let hasLabels = azimuthLayers.label.isVisible
        if hasLabels { azimuthLayers.showLabels(except: nil) }
        focusSwap = Task { [weak self] in
            try? await Task.sleep(for: Self.wedgeLayout)
            guard !Task.isCancelled else { return }
            self?.swapWedges(to: id)
            if hasLabels { try? await Task.sleep(for: Self.labelPlacement - Self.wedgeLayout) }
            guard !Task.isCancelled else { return }
            self?.finishHandover(to: shape)
        }
    }

    private func swapWedges(to id: String?) {
        guard id != focusedID else { return }
        if let focusedID { setFocused(focusedID, false) }
        focusedID = id
        if let id { setFocused(id, true) }
    }

    // MapLibre drops a state set before a new style's first frame
    func keepFocus() {
        guard let focusedID, azimuths.featureState(featureID: focusedID) == nil || focus.featureState(featureID: focusedID) == nil else { return }
        setFocused(focusedID, true)
    }

    private func setFocused(_ id: String, _ isFocused: Bool) {
        for source in [azimuths, focus] {
            source.setFeatureState(featureID: id, state: [AzimuthLayers.focusedState: isFocused])
        }
    }

    private func finishHandover(to shape: MLNShapeCollectionFeature) {
        handover.finish()
        azimuthLayers.showLabels(except: handover.locationID)
        assign(shape, to: focus)
    }

    func setSelectedLinks(_ ids: [Int]) {
        let selected = NSPredicate(format: "%K IN %@", FeatureKey.id, (ids.isEmpty ? [Self.noLink] : ids) as NSArray)
        linkSelected.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [Self.equals(FeatureKey.kind, LinkKind.line), selected])
    }

    func setSelectedEMF(_ ids: [String]) {
        let selected = (ids.isEmpty ? [Self.noSpot] : ids) as NSArray
        plannedEMFFrames.predicate = NSPredicate(format: "NOT (%K IN %@)", FeatureKey.id, selected)
        plannedEMFSelected.predicate = NSPredicate(format: "%K IN %@", FeatureKey.id, selected)
    }

    // Opacity only repaints the pins, visibility would lay them all out again
    func showOnly(_ marker: CoverageMarker?) {
        if let loneMarker {
            style.removeLayer(loneMarker.layer)
            style.removeSource(loneMarker.source)
        }
        loneMarker = marker.map(addLoneMarker)
        let opacity = NSExpression(forConstantValue: marker == nil ? 1 : 0)
        pointCircles.circleOpacity = opacity
        pointCircles.circleStrokeOpacity = opacity
        pointPies.iconOpacity = opacity
        estimatedRings.iconOpacity = opacity
    }

    private func addLoneMarker(_ marker: CoverageMarker) -> (source: MLNShapeSource, layer: MLNSymbolStyleLayer) {
        let feature = MapFeatures.point(marker.coordinate, [:], id: marker.selection.featureID)
        let source = MLNShapeSource(identifier: SourceID.loneMarker, shape: feature, options: nil)
        style.addSource(source)
        let layer = MLNSymbolStyleLayer(identifier: LayerID.loneMarker, source: source)
        layer.iconImageName = NSExpression(forConstantValue: marker.image.name)
        layer.iconScale = marker.image.isRing ? estimatedRings.iconScale : pointPies.iconScale
        layer.overlapFreely()
        style.insertLayer(layer, below: selectionHalo)
        return (source, layer)
    }

    static var featureColor: NSExpression {
        NSExpression(mglJSONObject: ["to-color", ["get", FeatureKey.color]])
    }

    static func byZoom(_ stops: [(zoom: Double, value: Double)]) -> NSExpression {
        let head: [Any] = ["interpolate", ["linear"], ["zoom"]]
        return NSExpression(mglJSONObject: head + stops.flatMap { [$0.zoom, $0.value] as [Any] })
    }

    static func has(_ key: String) -> NSPredicate {
        NSPredicate(mglJSONObject: ["has", key])
    }

    static func equals(_ key: String, _ value: Int) -> NSPredicate {
        NSPredicate(format: "%K == %@", key, value as NSNumber)
    }
}

extension MLNSymbolStyleLayer {
    func overlapFreely() {
        iconAllowsOverlap = NSExpression(forConstantValue: true)
        iconIgnoresPlacement = NSExpression(forConstantValue: true)
    }
}
