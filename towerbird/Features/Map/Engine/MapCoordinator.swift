import MapKit
import MapLibre
import SwiftUI

@MainActor
final class MapCoordinator: NSObject, @preconcurrency MLNMapViewDelegate {
    var events: MapViewEvents?
    var onMoved: ((MKCoordinateRegion) -> Void)?
    var onTrackingChange: ((Bool) -> Void)?
    weak var tap: UITapGestureRecognizer?
    var touchedPin = false
    let basemapLoader = BasemapLoader()
    private(set) var layers: MapStyleLayers? {
        willSet { staleFocusID = layers?.focusedID ?? staleFocusID }
    }
    private var staleFocusID: String?
    let images = MarkerImages()
    private(set) var pins: [MapPin] = []
    private(set) var pinsRevision = 0
    var shapeBuild: Task<Void, Never>?
    private(set) var pinsByID: [MapSelection: MapPin] = [:]
    private(set) var selection: MapSelection?
    private(set) var selectedPin: MapPin?
    private(set) var prefs = MapLayerPreferences()
    private(set) var drawnLayers: Set<MapLayer> = []
    private(set) var microwaveLinks = Revised<[MicrowaveLinkGroup]>([], revision: -1)
    private(set) var spots = Revised<[PlannedEMFSpot]>([], revision: -1)
    private(set) var spotsByID: [String: PlannedEMFSpot] = [:]
    private(set) var rings = Revised<[EstimatedRing]>([], revision: -1)
    private(set) var estimatedCircle: EstimatedCircle?
    private(set) var focusedWedges: FocusedWedges?
    private(set) var trails: TrailsLayer?
    private(set) var coverage: CoverageLayer?
    private(set) var loneMarker: CoverageMarker?
    private(set) lazy var trailsDrawCheck = TrailsDrawCheck { [weak self] status in self?.events?.trailsStatus(status) }
    private var searchAnnotation: SearchPointAnnotation?
    private var userBalloon: UserBalloonAnnotation?
    private var userAvatar: UIImage?
    private(set) var coveredSides = UIEdgeInsets.zero
    private(set) var measureReference: CLLocationCoordinate2D?
    private(set) var showsMeasureCircle = false
    private(set) var savedMeasurements: [SavedMeasurement] = []
    private(set) lazy var measureView = MeasureOverlayView()
    private var accessibilityCache: AccessibilityCache?
    var applied = Applied()

    private static let gestures: MLNCameraChangeReason = [.gesturePan, .gesturePinch, .gestureRotate, .gestureZoomIn, .gestureZoomOut, .gestureOneFingerZoom, .gestureTilt]

    private struct AccessibilityCache {
        weak var container: UIView?
        let elements: [Any]
    }

    override init() {
        super.init()
        NotificationCenter.default.addObserver(self, selector: #selector(tileFailed(_:)), name: MapNetwork.tileFailed, object: nil)
    }

    func update(from state: MapRenderState, in mapView: MLNMapView) {
        if basemapLoader.basemap != state.basemap {
            layers = nil
            basemapLoader.load(state.basemap, into: mapView)
        }
        if pins != state.pins {
            pins = state.pins
            accessibilityCache = nil
            pinsRevision += 1
            pinsByID = Dictionary(pins.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        prefs = state.layers
        if drawnLayers != state.drawnLayers {
            drawnLayers = state.drawnLayers
            accessibilityCache = nil
        }
        microwaveLinks = state.microwaveLinks
        if spots != state.plannedEMF {
            spots = state.plannedEMF
            accessibilityCache = nil
            spotsByID = Dictionary(spots.value.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        }
        if rings != state.estimatedSites {
            rings = state.estimatedSites
            accessibilityCache = nil
        }
        estimatedCircle = state.estimatedCircle
        selection = state.selection
        if let selection, let pin = pinsByID[selection] {
            selectedPin = pin
        } else if selectedPin?.id != selection {
            selectedPin = nil
        }
        focusedWedges = state.focusedWedges
        trails = state.trails
        coverage = state.coverage
        if loneMarker != state.loneMarker {
            loneMarker = state.loneMarker
            accessibilityCache = nil
        }
        let reference = state.measureReference
        let measureChanged = !reference.isSame(as: measureReference) || state.showsMeasureCircle != showsMeasureCircle
        measureReference = reference
        showsMeasureCircle = state.showsMeasureCircle
        savedMeasurements = state.savedMeasurements
        sync(in: mapView)
        mapView.moveSearchMarker(&searchAnnotation, to: state.searchPoint)
        syncUserBalloon(state.selection, avatar: state.userAvatar, in: mapView)
        if measureChanged { measurementDidChange(in: mapView) }
    }

    func coverSides(_ sides: UIEdgeInsets, in mapView: MLNMapView) {
        coveredSides = sides
        trailsDrawCheck.coverSides(sides)
        measurementDidChange(in: mapView)
    }

    private func syncUserBalloon(_ selection: MapSelection?, avatar: UIImage?, in mapView: MLNMapView) {
        if userAvatar != avatar {
            userAvatar = avatar
            if let userBalloon { (mapView.view(for: userBalloon) as? UserBalloonView)?.avatar = avatar }
        }
        let coordinate = selection == .userLocation ? mapView.userLocation?.location?.coordinate : nil
        guard let coordinate else {
            if let userBalloon { mapView.removeAnnotation(userBalloon) }
            userBalloon = nil
            return
        }
        guard userBalloon == nil else { return }
        let balloon = UserBalloonAnnotation()
        balloon.coordinate = coordinate
        userBalloon = balloon
        mapView.addAnnotation(balloon)
    }

    func accessibilityElements(in container: UIView, mapView: MLNMapView) -> [Any] {
        if let accessibilityCache, accessibilityCache.container === container { return accessibilityCache.elements }
        let bounds = mapView.bounds
        var placed: [(point: CGPoint, element: MarkerAccessibilityElement)] = []
        func place(_ coordinate: CLLocationCoordinate2D, label: String, selection: MapSelection) {
            let point = mapView.convert(coordinate, toPointTo: mapView)
            guard bounds.contains(point) else { return }
            let element = MarkerAccessibilityElement(in: container, at: point, label: label) { [weak self] in self?.setSelection(selection) }
            placed.append((point, element))
        }
        if let loneMarker {
            place(loneMarker.coordinate, label: loneMarker.accessibilityLabel, selection: loneMarker.selection)
        } else {
            for pin in pins {
                place(pin.coordinate, label: pin.accessibilityLabel, selection: pin.id)
            }
            for ring in rings.value {
                place(ring.coordinate, label: ring.accessibilityLabel, selection: ring.selection)
            }
        }
        if drawnLayers.contains(.plannedEMF) {
            for spot in spots.value where spot.locationID == nil {
                place(spot.coordinate, label: spot.accessibilityLabel, selection: .plannedEMF(spot.id))
            }
        }
        placed.sort { ($0.point.y, $0.point.x) < ($1.point.y, $1.point.x) }
        let elements: [Any] = placed.map(\.element) + [mapView]
        accessibilityCache = AccessibilityCache(container: container, elements: elements)
        return elements
    }

    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
        guard let basemap = basemapLoader.basemap else { return }
        basemapLoader.didLoad()
        images.reset()
        applied = Applied()
        layers = nil
        layers = MapStyleLayers(style: style, basemap: basemap, tint: UIColor.tintColor.resolvedColor(with: mapView.traitCollection), staleFocusID: staleFocusID)
        sync(in: mapView)
    }

    func mapViewDidFailLoadingMap(_ mapView: MLNMapView, withError error: Error) {
        basemapLoader.retryLater(in: mapView)
    }

    func mapView(_ mapView: MLNMapView, didFailToLoadImage imageName: String) -> UIImage? {
        images.image(named: imageName, traits: mapView.traitCollection)
    }

    func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
        regionDidChange(in: mapView)
    }

    func regionDidChange(in mapView: MLNMapView) {
        let viewport = mapView.viewport
        accessibilityCache = nil
        events?.regionDidChange(viewport.region, viewport.zoom)
        if measureReference != nil { drawMeasurement(in: mapView, reportsTarget: true) }
        onMoved?(viewport.flatRegion)
    }

    @objc(mapViewRegionIsChanging:)
    func mapViewRegionIsChanging(_ mapView: MLNMapView) {
        trailsDrawCheck.regionIsChanging()
        guard measureReference != nil else { return }
        drawMeasurement(in: mapView, reportsTarget: true)
    }

    @objc(mapView:regionWillChangeWithReason:animated:)
    func mapView(_ mapView: MLNMapView, regionWillChangeWith reason: MLNCameraChangeReason, animated: Bool) {
        trailsDrawCheck.regionIsChanging()
        if !reason.isDisjoint(with: Self.gestures) { events?.movedByHand() }
    }

    @objc(mapViewDidBecomeIdle:)
    func mapViewDidBecomeIdle(_ mapView: MLNMapView) {
        trailsDrawCheck.idle(in: mapView)
        layers?.keepFocus()
    }

    @objc private func tileFailed(_ note: Notification) {
        guard let failure = MapNetwork.failure(in: note) else { return }
        trailsDrawCheck.tileFailed(failure)
    }

    @objc(mapView:didChangeUserTrackingMode:animated:)
    func mapView(_ mapView: MLNMapView, didChange mode: MLNUserTrackingMode, animated: Bool) {
        onTrackingChange?(mode != .none)
    }

    @objc(mapView:didUpdateUserLocation:)
    func mapView(_ mapView: MLNMapView, didUpdate userLocation: MLNUserLocation?) {
        guard let userBalloon, let coordinate = userLocation?.location?.coordinate else { return }
        userBalloon.coordinate = coordinate
    }

    @objc(mapView:viewForAnnotation:)
    func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
        if annotation is SearchPointAnnotation {
            return mapView.dequeueReusableAnnotationView(withIdentifier: PulseMarkerView.reuseID) ?? PulseMarkerView.make()
        }
        guard annotation is UserBalloonAnnotation else { return nil }
        let view = mapView.dequeueReusableAnnotationView(withIdentifier: UserBalloonView.reuseID) as? UserBalloonView ?? UserBalloonView.make()
        view.avatar = userAvatar
        return view
    }

    @objc(mapView:didSelectAnnotation:)
    func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
        mapView.deselectAnnotation(annotation, animated: false)
    }
}
