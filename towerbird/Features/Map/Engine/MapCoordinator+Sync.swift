import MapLibre
import UIKit

extension MapCoordinator {
    struct Applied {
        var points: Int?
        var azimuths: AzimuthBuild?
        var links: Int?
        var plannedEMF: Int?
        var estimatedSites: Int?
        var estimatedCircle: EstimatedCircle?
        var selection: MapPin?
        var linkSelection: SelectionKey?
        var selectedLinks: [Int]?
        var spotSelection: SelectionKey?
        var selectedEMF: [String]?
        var drawn: DrawnBuild?
        var focus: FocusBuild?
        var measurements: MeasureBuild?
        var trails: TrailsBuild?
        var loneMarker: CoverageMarker?
    }

    struct TrailsBuild: Equatable {
        let layer: TrailsLayer?
        let isDark: Bool
    }

    struct SelectionKey: Equatable {
        let selection: MapSelection?
        let revision: Int
    }

    struct FocusBuild: Equatable {
        let wedges: FocusedWedges?
        let style: AzimuthStyle
    }

    struct MeasureBuild: Equatable {
        let ids: [UUID]
        let showsCircles: Bool
    }

    struct AzimuthBuild: Equatable {
        let pins: Int
        let style: AzimuthStyle
    }

    struct DrawnBuild: Equatable {
        let layers: Set<MapLayer>
        let prefs: MapLayerPreferences
    }

    func sync(in mapView: MLNMapView) {
        guard let layers, let style = mapView.style, let basemap = basemapLoader.basemap else { return }
        let traits = mapView.traitCollection
        layers.setLineMode(prefs.azimuthSpread <= 0)
        syncShapes(of: layers, in: style, traits: traits)
        if applied.plannedEMF != spots.revision {
            applied.plannedEMF = spots.revision
            let built = MapFeatures.plannedEMF(spots.value, isDark: basemap.isDark)
            images.register(built.images, in: style, traits: traits)
            layers.assign(built.shape, to: layers.plannedEMF)
        }
        if applied.estimatedSites != rings.revision {
            applied.estimatedSites = rings.revision
            let built = MapFeatures.estimatedSites(rings.value)
            images.register(built.images, in: style, traits: traits)
            layers.assign(built.shape, to: layers.estimatedSites)
        }
        if applied.estimatedCircle != estimatedCircle {
            applied.estimatedCircle = estimatedCircle
            layers.assign(MapFeatures.estimatedCircle(estimatedCircle), to: layers.estimatedCircle)
        }
        if applied.selection != selectedPin {
            applied.selection = selectedPin
            let built = MapFeatures.selection(selectedPin)
            images.register(built.images, in: style, traits: traits)
            layers.assign(built.shape, to: layers.selection)
        }
        let linkSelection = SelectionKey(selection: selection, revision: microwaveLinks.revision)
        if applied.linkSelection != linkSelection {
            applied.linkSelection = linkSelection
            let ids = selectedLinkIDs
            if applied.selectedLinks != ids {
                applied.selectedLinks = ids
                layers.setSelectedLinks(ids)
            }
        }
        let spotSelection = SelectionKey(selection: selection, revision: spots.revision)
        if applied.spotSelection != spotSelection {
            applied.spotSelection = spotSelection
            let ids = selectedSpotIDs
            if applied.selectedEMF != ids {
                applied.selectedEMF = ids
                layers.setSelectedEMF(ids)
            }
        }
        let drawnBuild = DrawnBuild(layers: drawnLayers, prefs: prefs)
        if applied.drawn != drawnBuild {
            applied.drawn = drawnBuild
            layers.setDrawn(drawnLayers, prefs: prefs)
        }
        let focusBuild = FocusBuild(wedges: focusedWedges, style: AzimuthStyle(prefs))
        if applied.focus != focusBuild {
            applied.focus = focusBuild
            let built = focusBuild.wedges.map { MapFeatures.focus($0, style: focusBuild.style) } ?? MapFeatures.Azimuths(wedges: [], labels: [])
            layers.setFocus(built, on: focusBuild.wedges.flatMap { MapSelection.location($0.locationID).featureID })
        }
        // Prefetch can't be turned off for one source, and its tiles draw squares 16 times too wide
        mapView.prefetchesTiles = trails == nil && coverage?.squares == nil
        let trailsBuild = TrailsBuild(layer: trails, isDark: basemap.isDark)
        if applied.trails != trailsBuild {
            let tilesChanged = applied.trails?.layer?.tilesKey != trails?.tilesKey || applied.trails == nil
            applied.trails = trailsBuild
            layers.trails.show(trails, isDark: basemap.isDark)
            trailsDrawCheck.layerChanged(trails, tilesChanged: tilesChanged, in: mapView)
        }
        layers.coverage.show(coverage)
        if applied.loneMarker != loneMarker {
            applied.loneMarker = loneMarker
            if let loneMarker { images.register([loneMarker.image], in: style, traits: traits) }
            layers.showOnly(loneMarker)
        }
        let measureBuild = MeasureBuild(ids: savedMeasurements.map(\.id), showsCircles: showsMeasureCircle)
        if applied.measurements != measureBuild {
            applied.measurements = measureBuild
            layers.assign(MapFeatures.measurements(savedMeasurements, showsCircles: measureBuild.showsCircles), to: layers.measurements)
        }
    }

    private func syncShapes(of layers: MapStyleLayers, in style: MLNStyle, traits: UITraitCollection) {
        var build = ShapeBuild()
        if applied.points != pinsRevision {
            applied.points = pinsRevision
            build.points = pins
        }
        let azimuthBuild = AzimuthBuild(pins: pinsRevision, style: AzimuthStyle(prefs))
        if drawnLayers.contains(.azimuths), applied.azimuths != azimuthBuild {
            applied.azimuths = azimuthBuild
            build.azimuths = .init(pins: pins, style: azimuthBuild.style)
        }
        if applied.links != microwaveLinks.revision {
            applied.links = microwaveLinks.revision
            build.links = microwaveLinks.value
        }
        guard !build.isEmpty else { return }
        // Waits for the previous build, so older data can't replace newer
        let previous = shapeBuild
        // Weak, so layers of a replaced style go away before they touch a removed source
        shapeBuild = Task { [weak self, weak layers, weak style] in
            await previous?.value
            let shapes = await Task.detached(priority: .userInitiated) { build.shapes() }.value
            guard let self, let layers, let style, self.layers === layers else { return }
            assign(shapes, to: layers, in: style, traits: traits)
        }
    }

    private func assign(_ shapes: ShapeBuild.Shapes, to layers: MapStyleLayers, in style: MLNStyle, traits: UITraitCollection) {
        if let points = shapes.points {
            images.register(points.images, in: style, traits: traits)
            layers.assign(points.shape, to: layers.points)
        }
        if let azimuths = shapes.azimuths { layers.assignAzimuths(azimuths) }
        if let links = shapes.links { layers.assign(links, to: layers.links) }
    }

    private var selectedLinkIDs: [Int] {
        guard case let .links(ids) = selection else { return [] }
        return microwaveLinks.value.containing(linkIDs: ids).map(\.id)
    }

    private var selectedSpotIDs: [String] {
        switch selection {
        case .plannedEMF: [selection?.featureID].compactMap { $0 }
        case let .location(locationID): spots.value.filter { $0.locationID == locationID }.compactMap(\.selection.featureID)
        default: []
        }
    }
}
