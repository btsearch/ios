import MapKit
import MapLibre
import Observation

@MainActor
@Observable
final class MapController {
    private(set) var isFollowing = false
    private(set) var isTilted = false
    var coveredSides = UIEdgeInsets.zero {
        didSet { if coveredSides != oldValue { coordinator.coverSides(coveredSides, in: mapView) } }
    }

    @ObservationIgnored var furniture = MapFurniture()
    @ObservationIgnored var onResize: (() -> Void)?
    @ObservationIgnored private(set) var backdrop: UIView?

    @ObservationIgnored private let mapView: MLNMapView
    @ObservationIgnored private let coordinator = MapCoordinator()
    @ObservationIgnored private var awaitsHome: Bool
    @ObservationIgnored private var resumesFollowingAfterMove = false
    @ObservationIgnored private var shownSelection: MapSelection?
    @ObservationIgnored private var pendingPlacement: (() -> Void)?
    @ObservationIgnored private var compassTarget: CGRect?
    @ObservationIgnored private var compassSettling: Task<Void, Never>?
    @ObservationIgnored private let regionKey: String
    @ObservationIgnored private var showsUserLocation: Bool?
    @ObservationIgnored private(set) var laidOutSize: CGSize?

    private static let minimumZoom: Double = 3
    private static let followSpan: CLLocationDegrees = 0.04
    private static let tiltedPitch: CGFloat = 60
    private static let holdDuration: TimeInterval = 0.5
    private static let holdMovement: CGFloat = 12
    private static let fallbackHome = BBox(west: 14.0, south: 48.9, east: 24.2, north: 55.8)

    static func home(for countries: [Country]) -> BBox? {
        BBox.enclosing(countries.compactMap(\.defaultView))
    }

    init(home: BBox?, regionKey: String) {
        self.regionKey = regionKey
        mapView = .configured()
        mapView.delegate = coordinator
        mapView.compassView.compassVisibility = .adaptive
        mapView.compassViewPosition = .topRight
        mapView.showsScale = false
        mapView.automaticallyAdjustsContentInset = false
        mapView.minimumZoomLevel = Self.minimumZoom
        mapView.maximumZoomLevel = MapBasemap.defaultMaxZoom
        let saved = UserDefaults.standard.mapRegion(forKey: regionKey)
        awaitsHome = saved == nil && home == nil
        if let saved {
            place(saved)
        } else {
            fit(home ?? Self.fallbackHome, padding: .zero, animated: false)
        }
        coordinator.onMoved = { [weak self] region in self?.didMove(to: region) }
        coordinator.onTrackingChange = { [weak self] isFollowing in
            guard let self, self.isFollowing != isFollowing else { return }
            self.isFollowing = isFollowing
        }
        let hold = UILongPressGestureRecognizer(target: coordinator, action: #selector(MapCoordinator.handleLongPress(_:)))
        hold.minimumPressDuration = Self.holdDuration
        hold.allowableMovement = Self.holdMovement
        hold.delegate = coordinator
        mapView.addGestureRecognizer(hold)
        let tap = UITapGestureRecognizer(target: coordinator, action: #selector(MapCoordinator.handleTap(_:)))
        tap.delegate = coordinator
        // A short tap fails the hold as the finger lifts, so this adds no delay
        tap.require(toFail: hold)
        mapView.addGestureRecognizer(tap)
        coordinator.tap = tap
    }

    var region: MKCoordinateRegion { mapView.viewport.flatRegion }

    var userLocation: CLLocation? { mapView.userLocation?.location }

    var crosshairCoordinate: CLLocationCoordinate2D { mapView.crosshairCoordinate(beside: coveredSides) }

    func isShown(in container: MapContainerView) -> Bool {
        mapView.superview === container
    }

    func tearDown() {
        coordinator.events = nil
        backdrop = nil
        stopFollowing()
        mapView.showsUserLocation = false
    }

    func show(in container: MapContainerView) {
        if mapView.superview !== container {
            mapView.removeFromSuperview()
            mapView.frame = container.bounds
            mapView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            container.addSubview(mapView)
        }
        render(in: container)
    }

    func render(in container: MapContainerView) {
        guard isShown(in: container), let rendered = container.rendered else { return }
        let state = rendered.state
        applyUserLocation(state.showsUserLocation)
        if state.selection != shownSelection, state.selection != nil { resumesFollowingAfterMove = false }
        shownSelection = state.selection
        coordinator.events = rendered.events
        coordinator.update(from: state, in: mapView)
    }

    func sheetHeight(fitting contentHeight: CGFloat) -> CGFloat? {
        mapView.room.sheetHeight(fitting: contentHeight)
    }

    func boundsDidChange() {
        if let pendingPlacement { whenLaidOut(pendingPlacement) }
        coordinator.regionDidChange(in: mapView)
        settleCompass()
        let size = mapView.bounds.size
        guard size.width > 0, size.height > 0, size != laidOutSize else { return }
        let isFirstLayout = laidOutSize == nil
        laidOutSize = size
        if !isFirstLayout { onResize?() }
    }

    func accessibilityElements(in container: MapContainerView) -> [Any]? {
        guard isShown(in: container) else { return nil }
        return coordinator.accessibilityElements(in: container, mapView: mapView)
    }

    // A snapshot view is cheap and captures the map's Metal content
    func captureBackdrop() {
        guard coordinator.events != nil, mapView.window != nil, let view = mapView.snapshotView(afterScreenUpdates: false) else { return }
        backdrop = view
    }

    func releaseBackdrop() {
        backdrop = nil
    }

    // The map places its own compass, so it's moved by how far it is from the slot
    func placeCompass(at frameInWindow: CGRect) {
        compassTarget = frameInWindow
        settleCompass()
    }

    func setCompassHidden(_ isHidden: Bool) {
        UIView.animate(withDuration: 0.2) { [mapView] in
            mapView.compassView.compassVisibility = isHidden ? .hidden : .adaptive
        }
    }

    // MapLibre moves the compass only after the layout that reports a new safe area
    func settleCompass() {
        layoutCompass()
        compassSettling?.cancel()
        compassSettling = Task { [weak self] in
            await Task.yield()
            guard !Task.isCancelled else { return }
            self?.layoutCompass()
        }
    }

    private func layoutCompass() {
        guard let compassTarget, mapView.window != nil else { return }
        mapView.layoutIfNeeded()
        let target = mapView.convert(compassTarget, from: nil)
        let current = mapView.compassView.frame
        let dx = current.midX - target.midX
        let dy = target.midY - current.midY
        guard abs(dx) > 0.5 || abs(dy) > 0.5 else { return }
        let margins = mapView.compassViewMargins
        mapView.compassViewMargins = CGPoint(x: margins.x + dx, y: margins.y + dy)
    }

    func followUser() {
        awaitsHome = false
        if let coordinate = userLocation?.coordinate {
            let level = fittedZoom(span: Self.followSpan, at: coordinate)
            if mapView.zoomLevel < level {
                resumesFollowingAfterMove = true
                mapView.setCenter(coordinate, zoomLevel: level, animated: true)
                return
            }
        }
        mapView.setUserTrackingMode(.follow, animated: true, completionHandler: nil)
    }

    // Following would pull the map back to the user
    private func stopFollowing() {
        awaitsHome = false
        resumesFollowingAfterMove = false
        guard mapView.userTrackingMode != .none else { return }
        mapView.setUserTrackingMode(.none, animated: false, completionHandler: nil)
    }

    func toggleTilt() {
        let camera = mapView.camera
        let pitch: CGFloat = mapView.isTilted ? 0 : Self.tiltedPitch
        let tilted = MLNMapCamera(lookingAtCenter: camera.centerCoordinate, acrossDistance: camera.viewingDistance, pitch: pitch, heading: camera.heading)
        mapView.setCamera(tilted, animated: true)
    }

    func showHome(_ home: BBox?) {
        guard awaitsHome, let home else { return }
        awaitsHome = false
        fit(home, padding: .zero, animated: false)
    }

    func fly(to coordinate: CLLocationCoordinate2D, framing: MapFraming, under cover: MapCover) async {
        stopFollowing()
        let level = fittedZoom(span: framing.span, at: coordinate)
        let offset = mapView.room.landingOffset(under: cover)
        let degreesPerPoint = MapZoom.degreesPerPoint(at: level)
        let center = CLLocationCoordinate2D(
            latitude: coordinate.latitude + Double(offset.dy) * degreesPerPoint * cos(coordinate.latitude * .pi / 180),
            longitude: coordinate.longitude - Double(offset.dx) * degreesPerPoint
        )
        await withCheckedContinuation { flown in
            mapView.setCenter(center, zoomLevel: level, direction: mapView.direction, animated: true) { flown.resume() }
        }
    }

    func fit(_ coordinates: [CLLocationCoordinate2D], under cover: MapCover, animated: Bool = true) {
        guard let box = BBox(enclosing: coordinates) else { return }
        stopFollowing()
        fit(box, padding: mapView.room.listPadding(under: cover, around: furniture), animated: animated)
    }

    func fit(_ coordinates: [CLLocationCoordinate2D], around place: CLLocationCoordinate2D, minimumZoom: Double, under cover: MapCover, animated: Bool = true) {
        guard let box = BBox(enclosing: coordinates + [place]) else { return }
        stopFollowing()
        whenLaidOut { [mapView, furniture] in
            let padding = mapView.room.coveragePadding(under: cover, around: furniture)
            let camera = FittedCamera(fitting: box, around: place, in: mapView.bounds.size, padding: padding, minimumZoom: minimumZoom)
            mapView.setCenter(camera.center, zoomLevel: min(camera.zoom, mapView.maximumZoomLevel), direction: 0, animated: animated)
        }
    }

    func reveal(_ coordinate: CLLocationCoordinate2D, under cover: MapCover, animated: Bool = true) {
        let bounds = mapView.bounds
        guard bounds.height > 0, let target = mapView.room.center(under: cover, around: furniture) else { return }
        let point = mapView.convert(coordinate, toPointTo: mapView)
        let shift = CGPoint(x: point.x - target.x, y: point.y - target.y)
        guard abs(shift.x) > 1 || abs(shift.y) > 1 else { return }
        let center = mapView.convert(CGPoint(x: bounds.midX + shift.x, y: bounds.midY + shift.y), toCoordinateFrom: mapView)
        guard CLLocationCoordinate2DIsValid(center) else { return }
        stopFollowing()
        mapView.setCenter(center, animated: animated)
    }

    private func fittedZoom(span: CLLocationDegrees, at coordinate: CLLocationCoordinate2D) -> Double {
        guard let level = MapZoom.level(fitting: span, in: mapView.bounds.size, at: coordinate.latitude) else { return mapView.zoomLevel }
        return min(level, mapView.maximumZoomLevel)
    }

    private func place(_ region: MKCoordinateRegion) {
        whenLaidOut { [mapView] in
            mapView.setCenter(region.center, zoomLevel: MapZoom.level(of: region, width: mapView.bounds.width), animated: false)
        }
    }

    private func fit(_ box: BBox, padding: UIEdgeInsets, animated: Bool) {
        let bounds = MLNCoordinateBoundsMake(
            CLLocationCoordinate2D(latitude: box.south, longitude: box.west),
            CLLocationCoordinate2D(latitude: box.north, longitude: box.east)
        )
        whenLaidOut { [mapView] in
            mapView.setCamera(mapView.cameraThatFitsCoordinateBounds(bounds, edgePadding: padding), animated: animated)
        }
    }

    private func whenLaidOut(_ placement: @escaping () -> Void) {
        guard mapView.bounds.width > 0, mapView.bounds.height > 0 else {
            pendingPlacement = placement
            return
        }
        pendingPlacement = nil
        // The camera uses the size from the map's last layout
        mapView.layoutIfNeeded()
        placement()
    }

    // Only on a change, following turns the dot on while permission is still being asked
    private func applyUserLocation(_ isAllowed: Bool) {
        guard showsUserLocation != isAllowed else { return }
        if showsUserLocation == true { stopFollowing() }
        showsUserLocation = isAllowed
        mapView.showsUserLocation = isAllowed
    }

    private func didMove(to region: MKCoordinateRegion) {
        if resumesFollowingAfterMove {
            resumesFollowingAfterMove = false
            mapView.setUserTrackingMode(.follow, animated: true, completionHandler: nil)
        }
        UserDefaults.standard.setMapRegion(region, forKey: regionKey)
        let tilted = mapView.isTilted
        if isTilted != tilted { isTilted = tilted }
    }
}

private extension UserDefaults {
    func mapRegion(forKey key: String) -> MKCoordinateRegion? {
        guard let values = array(forKey: key) as? [Double], values.count == 4 else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: values[0], longitude: values[1]), span: MKCoordinateSpan(latitudeDelta: values[2], longitudeDelta: values[3]))
    }

    func setMapRegion(_ region: MKCoordinateRegion, forKey key: String) {
        set([region.center.latitude, region.center.longitude, region.span.latitudeDelta, region.span.longitudeDelta], forKey: key)
    }
}
