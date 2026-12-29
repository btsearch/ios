import MapKit
import MapLibre
import SwiftUI

struct PlacePickerMap: UIViewRepresentable {
    struct Pin: Equatable {
        let id: Int
        let latitude: Double
        let longitude: Double
        let image: MarkerImage
        let label: String

        var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
    }

    @MainActor
    final class Camera {
        fileprivate weak var map: MLNMapView?

        func showUser() {
            map?.setUserTrackingMode(.follow, animated: true, completionHandler: nil)
        }
    }

    let basemap: MapBasemap
    let start: MKCoordinateRegion
    var camera: Camera?
    let pins: [Pin]
    let markedPoint: CLLocationCoordinate2D?
    let markedLabel: String
    let showsUserLocation: Bool
    var compassTop: CGFloat = 8
    var regionDidChange: (MKCoordinateRegion) -> Void = { _ in }
    let tapped: (_ pinID: Int?, _ coordinate: CLLocationCoordinate2D) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PlacePickerContainer {
        let container = PlacePickerContainer()
        let map = container.mapView
        map.delegate = context.coordinator
        map.showsScale = true
        map.allowsTilting = false
        map.compassViewMargins = CGPoint(x: 16, y: compassTop)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        for case let other as UITapGestureRecognizer in map.gestureRecognizers ?? [] where other.numberOfTapsRequired > 1 {
            tap.require(toFail: other)
        }
        map.addGestureRecognizer(tap)
        camera?.map = map
        context.coordinator.pendingStart = start
        container.coordinator = context.coordinator
        return container
    }

    func updateUIView(_ container: PlacePickerContainer, context: Context) {
        context.coordinator.update(from: self, in: container.mapView)
    }

    static func dismantleUIView(_ container: PlacePickerContainer, coordinator: Coordinator) {
        container.mapView.showsUserLocation = false
        container.mapView.delegate = nil
    }

    @MainActor
    final class Coordinator: NSObject, @preconcurrency MLNMapViewDelegate {
        fileprivate var pendingStart: MKCoordinateRegion?
        private var shown: PlacePickerMap?
        private var drawnPins: [Pin]?
        private var source: MLNShapeSource?
        private var marker: SearchPointAnnotation?
        private let images = MarkerImages()
        private let basemapLoader = BasemapLoader()
        private var accessibilityCache: [Any]?

        private static let pinsID = "picker-pins"
        private static let touchRadius: CGFloat = 22

        fileprivate func update(from map: PlacePickerMap, in view: MLNMapView) {
            // Following turns the dot on while permission is still being asked
            if shown?.showsUserLocation != map.showsUserLocation { view.showsUserLocation = map.showsUserLocation }
            if shown?.pins != map.pins { accessibilityCache = nil }
            shown = map
            if basemapLoader.basemap != map.basemap {
                source = nil
                basemapLoader.load(map.basemap, into: view)
            }
            drawPins(in: view)
            view.moveSearchMarker(&marker, to: map.markedPoint)
        }

        private func drawPins(in view: MLNMapView) {
            guard let source, let style = view.style, let pins = shown?.pins, drawnPins != pins else { return }
            drawnPins = pins
            images.register(Set(pins.map(\.image)), in: style, traits: view.traitCollection)
            source.shape = MLNShapeCollectionFeature(shapes: pins.map { MapFeatures.point($0.coordinate, [FeatureKey.image: $0.image.name]) })
        }

        func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
            basemapLoader.didLoad()
            images.reset()
            drawnPins = nil
            let source = MLNShapeSource(identifier: Self.pinsID, shape: nil, options: nil)
            style.addSource(source)
            let layer = MLNSymbolStyleLayer(identifier: Self.pinsID, source: source)
            layer.iconImageName = NSExpression(forKeyPath: FeatureKey.image)
            layer.overlapFreely()
            style.addLayer(layer)
            self.source = source
            drawPins(in: mapView)
        }

        func mapViewDidFailLoadingMap(_ mapView: MLNMapView, withError error: Error) {
            basemapLoader.retryLater(in: mapView)
        }

        fileprivate func accessibilityElements(in container: UIView, mapView: MLNMapView) -> [Any] {
            if let accessibilityCache { return accessibilityCache }
            let pins = (shown?.pins ?? [])
                .map { (pin: $0, point: mapView.convert($0.coordinate, toPointTo: mapView)) }
                .filter { mapView.bounds.contains($0.point) }
                .sorted { ($0.point.y, $0.point.x) < ($1.point.y, $1.point.x) }
            let elements: [Any] = pins.map { pin, point in
                MarkerAccessibilityElement(in: container, at: point, label: pin.label) { [weak self] in self?.shown?.tapped(pin.id, pin.coordinate) }
            } + [mapView]
            accessibilityCache = elements
            return elements
        }

        fileprivate func didLayOut(_ mapView: MLNMapView) {
            accessibilityCache = nil
            guard let start = pendingStart, mapView.bounds.width > 0 else { return }
            mapView.setCenter(start.center, zoomLevel: MapZoom.level(of: start, width: mapView.bounds.width), animated: false)
            pendingStart = nil
            // State mustn't change during a layout pass
            DispatchQueue.main.async { [weak self, weak mapView] in
                guard let self, let mapView else { return }
                shown?.regionDidChange(mapView.viewport.flatRegion)
            }
        }

        func mapView(_ mapView: MLNMapView, didFailToLoadImage imageName: String) -> UIImage? {
            images.image(named: imageName, traits: mapView.traitCollection)
        }

        func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
            accessibilityCache = nil
            guard pendingStart == nil else { return }
            shown?.regionDidChange(mapView.viewport.flatRegion)
        }

        @objc(mapView:viewForAnnotation:)
        func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
            guard annotation is SearchPointAnnotation else { return nil }
            let view = PulseMarkerView.make()
            view.accessibilityLabel = shown?.markedLabel
            return view
        }

        @objc fileprivate func handleTap(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let view = gesture.view as? MLNMapView, let shown else { return }
            let point = gesture.location(in: view)
            let drawn = source == nil ? [] : shown.pins
            let nearest = drawn
                .map { pin in
                    let place = view.convert(pin.coordinate, toPointTo: view)
                    return (id: pin.id, distance: hypot(place.x - point.x, place.y - point.y))
                }
                .min { $0.distance < $1.distance }
            let pinID = nearest.flatMap { $0.distance <= Self.touchRadius ? $0.id : nil }
            shown.tapped(pinID, view.convert(point, toCoordinateFrom: view))
        }
    }
}

final class PlacePickerContainer: UIView {
    fileprivate let mapView = MLNMapView.configured()
    fileprivate weak var coordinator: PlacePickerMap.Coordinator?

    override var accessibilityElements: [Any]? {
        get { coordinator?.accessibilityElements(in: self, mapView: mapView) }
        set {}
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        addSubview(mapView)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func layoutSubviews() {
        super.layoutSubviews()
        mapView.frame = bounds
        mapView.layoutIfNeeded()
        coordinator?.didLayOut(mapView)
    }
}
