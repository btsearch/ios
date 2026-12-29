import CoreLocation
import MapLibre
import UIKit

extension MapCoordinator: UIGestureRecognizerDelegate {
    private static let pinTouchSide: CGFloat = 36
    private static let frameTouchSide: CGFloat = 48
    private static let linkTolerance: CGFloat = 12
    private static let overlapTolerance: CGFloat = 3
    private static let maximumOpenedLinks = 20
    private static let userDotHitRadius: CGFloat = 22

    @objc func handleLongPress(_ gesture: UILongPressGestureRecognizer) {
        guard gesture.state == .began, let mapView = gesture.view as? MLNMapView, let events else { return }
        let point = gesture.location(in: mapView)
        let pin = nearestPin(to: point, in: mapView)
        let coordinate = pin.flatMap(coordinate(of:)) ?? mapView.convert(point, toCoordinateFrom: mapView)
        guard CLLocationCoordinate2DIsValid(coordinate) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        events.longPress(coordinate)
    }

    @objc func handleTap(_ gesture: UITapGestureRecognizer) {
        guard gesture.state == .ended, let mapView = gesture.view as? MLNMapView, events != nil else { return }
        let point = gesture.location(in: mapView)
        if hitsUserDot(point, in: mapView) {
            setSelection(.userLocation)
            return
        }
        if let pin = nearestPin(to: point, in: mapView) {
            setSelection(pin)
            return
        }
        if let site = nearestEstimatedSite(to: point, in: mapView) {
            setSelection(site)
            return
        }
        if let spot = nearestFrame(to: point, in: mapView) {
            setSelection(spot.locationID.map { .location($0) } ?? spot.selection)
            return
        }
        let links = linkHits(near: point, in: mapView)
        guard let nearest = links.first else {
            if let cellID = layers?.coverage.cellID(at: point, in: mapView) {
                events?.pickCoverageCell(cellID)
            } else {
                setSelection(nil)
            }
            return
        }
        let overlapping = links.prefix(while: { $0.distance <= nearest.distance + Self.overlapTolerance })
        setSelection(.links(overlapping.prefix(Self.maximumOpenedLinks).map { $0.id }))
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
        true
    }

    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
        guard let mapView = gestureRecognizer.view as? MLNMapView, let view = touch.view else { return true }
        if gestureRecognizer === tap { touchedPin = nearestPin(to: touch.location(in: mapView), in: mapView) != nil }
        return !view.isDescendant(of: mapView.compassView)
    }

    // Waiting to rule out a double tap would delay a pin's sheet by a third of a second
    func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldRequireFailureOf other: UIGestureRecognizer) -> Bool {
        guard gestureRecognizer === tap, let other = other as? UITapGestureRecognizer else { return false }
        return other.numberOfTapsRequired > 1 && !touchedPin
    }

    func setSelection(_ target: MapSelection?) {
        guard let events, selection != target else { return }
        events.select(target)
    }

    private func hitsUserDot(_ point: CGPoint, in mapView: MLNMapView) -> Bool {
        guard mapView.showsUserLocation, mapView.isUserLocationVisible, let coordinate = mapView.userLocation?.location?.coordinate else { return false }
        let center = mapView.convert(coordinate, toPointTo: mapView)
        return hypot(point.x - center.x, point.y - center.y) <= Self.userDotHitRadius
    }

    private func coordinate(of selection: MapSelection) -> CLLocationCoordinate2D? {
        if let pin = pinsByID[selection] { return pin.coordinate }
        return selectedPin.flatMap { $0.id == selection ? $0.coordinate : nil }
    }

    private func nearestPin(to point: CGPoint, in mapView: MLNMapView) -> MapSelection? {
        nearestFeatureID(to: point, side: Self.pinTouchSide, layers: loneMarker == nil ? MapStyleLayers.pointLayerIDs : MapStyleLayers.lonePointLayerIDs, in: mapView).flatMap(MapSelection.init(featureID:))
    }

    private func nearestEstimatedSite(to point: CGPoint, in mapView: MLNMapView) -> MapSelection? {
        guard loneMarker == nil, !rings.value.isEmpty else { return nil }
        return nearestFeatureID(to: point, side: Self.pinTouchSide, layers: MapStyleLayers.estimatedSiteLayerIDs, in: mapView).flatMap(MapSelection.init(featureID:))
    }

    private func nearestFrame(to point: CGPoint, in mapView: MLNMapView) -> PlannedEMFSpot? {
        guard drawnLayers.contains(.plannedEMF),
              let id = nearestFeatureID(to: point, side: Self.frameTouchSide, layers: MapStyleLayers.plannedEMFLayerIDs, in: mapView),
              case let .plannedEMF(spotID) = MapSelection(featureID: id) else { return nil }
        return spotsByID[spotID]
    }

    private func nearestFeatureID(to point: CGPoint, side: CGFloat, layers: Set<String>, in mapView: MLNMapView) -> String? {
        let area = CGRect(x: point.x - side / 2, y: point.y - side / 2, width: side, height: side)
        var best: (id: String, distance: CGFloat)?
        for feature in mapView.visibleFeatures(in: area, styleLayerIdentifiers: layers) {
            guard let id = feature.identifier as? String else { continue }
            let center = mapView.convert(feature.coordinate, toPointTo: mapView)
            let distance = hypot(point.x - center.x, point.y - center.y)
            if let best, best.distance <= distance { continue }
            best = (id, distance)
        }
        return best?.id
    }

    private func linkHits(near point: CGPoint, in mapView: MLNMapView) -> [(id: Int, distance: CGFloat)] {
        guard drawnLayers.contains(.microwaveLinks) else { return [] }
        var hits: [(id: Int, distance: CGFloat)] = []
        for group in microwaveLinks.value {
            let a = mapView.convert(group.a, toPointTo: mapView)
            let b = mapView.convert(group.b, toPointTo: mapView)
            let distance = Self.distance(from: point, toSegment: a, b)
            if distance <= Self.linkTolerance { hits.append((group.id, distance)) }
        }
        return hits.sorted { $0.distance < $1.distance }
    }

    private static func distance(from p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = min(max(((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared, 0), 1)
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }
}
