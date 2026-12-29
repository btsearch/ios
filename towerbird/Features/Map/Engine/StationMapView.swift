import MapKit
import SwiftUI

struct MapRenderState {
    var basemap: MapBasemap
    var pins: [MapPin]
    var drawnLayers: Set<MapLayer>
    var microwaveLinks: Revised<[MicrowaveLinkGroup]>
    var plannedEMF: Revised<[PlannedEMFSpot]>
    var estimatedSites: Revised<[EstimatedRing]>
    var estimatedCircle: EstimatedCircle?
    var layers: MapLayerPreferences
    var searchPoint: CLLocationCoordinate2D?
    var selection: MapSelection?
    var focusedWedges: FocusedWedges?
    var trails: TrailsLayer?
    var coverage: CoverageLayer?
    var loneMarker: CoverageMarker?
    var measureReference: CLLocationCoordinate2D?
    var showsMeasureCircle: Bool
    var savedMeasurements: [SavedMeasurement]
    var userAvatar: UIImage?
    var showsUserLocation: Bool
}

struct MapViewEvents {
    let select: (MapSelection?) -> Void
    let regionDidChange: (_ region: MKCoordinateRegion, _ zoom: Double) -> Void
    let longPress: (CLLocationCoordinate2D) -> Void
    let measureTarget: (CLLocationCoordinate2D) -> Void
    let trailsStatus: (TrailsStatus) -> Void
    let pickCoverageCell: (Int) -> Void
    let movedByHand: () -> Void
}

final class MapContainerView: UIView {
    weak var controller: MapController?
    fileprivate(set) var rendered: (state: MapRenderState, events: MapViewEvents)?
    private var reportedSize: CGSize = .zero
    private var reportedSafeArea: UIEdgeInsets = .zero

    override var accessibilityElements: [Any]? {
        get { controller?.accessibilityElements(in: self) }
        set {}
    }

    // Pushing a screen over the map takes it out of the window first
    override func willMove(toWindow newWindow: UIWindow?) {
        super.willMove(toWindow: newWindow)
        if newWindow == nil { controller?.captureBackdrop() }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else { return }
        controller?.show(in: self)
    }

    override func safeAreaInsetsDidChange() {
        super.safeAreaInsetsDidChange()
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard window != nil, let controller, controller.isShown(in: self) else { return }
        if bounds.size != reportedSize || bounds.size != controller.laidOutSize {
            reportedSize = bounds.size
            reportedSafeArea = safeAreaInsets
            controller.boundsDidChange()
        } else if safeAreaInsets != reportedSafeArea {
            reportedSafeArea = safeAreaInsets
            controller.settleCompass()
        }
    }
}

struct StationMapView: UIViewRepresentable {
    let state: MapRenderState
    let events: MapViewEvents
    let controller: MapController

    func makeUIView(context: Context) -> MapContainerView {
        let container = MapContainerView()
        container.controller = controller
        container.rendered = (state, events)
        return container
    }

    func updateUIView(_ container: MapContainerView, context: Context) {
        container.rendered = (state, events)
        controller.render(in: container)
    }
}

extension StationMapView {
    @MainActor
    init(store: MapStore, basemap: MapBasemap, userAvatar: UIImage?, showsUserLocation: Bool) {
        self.init(
            state: MapRenderState(store: store, basemap: basemap, userAvatar: userAvatar, showsUserLocation: showsUserLocation),
            events: MapViewEvents(store: store),
            controller: store.controller
        )
    }
}

extension MapRenderState {
    @MainActor
    init(store: MapStore, basemap: MapBasemap, userAvatar: UIImage?, showsUserLocation: Bool) {
        let measure = store.measure
        let loneMarker = store.observed.coverage.loneMarker
        self.init(
            basemap: basemap,
            pins: store.pins,
            drawnLayers: loneMarker == nil ? store.drawnLayers : [],
            microwaveLinks: store.microwaveLinks.drawn,
            plannedEMF: store.plannedEMF.drawn,
            estimatedSites: store.observed.estimatedSites.drawn,
            estimatedCircle: store.observed.estimatedSites.circle,
            layers: store.layerPreferences,
            searchPoint: store.searchPoint,
            selection: store.selection,
            focusedWedges: loneMarker == nil ? store.focusedWedges : nil,
            trails: store.observed.trails.layer,
            coverage: store.observed.coverage.layer,
            loneMarker: loneMarker,
            measureReference: measure.reference,
            showsMeasureCircle: measure.showsCircle,
            savedMeasurements: measure.saved,
            userAvatar: userAvatar,
            showsUserLocation: showsUserLocation
        )
    }
}

extension MapViewEvents {
    @MainActor
    init(store: MapStore) {
        let measure = store.measure
        self.init(
            select: { store.selectFromMap($0) },
            regionDidChange: { store.regionDidChange($0, zoom: $1) },
            longPress: { coordinate in withAnimation(.snappy) { store.startMeasuring(at: coordinate) } },
            measureTarget: { measure.target = $0 },
            trailsStatus: { store.observed.trails.statusDidChange($0) },
            pickCoverageCell: { store.pickCoverageCell($0) },
            movedByHand: { store.releaseCamera() }
        )
    }
}
