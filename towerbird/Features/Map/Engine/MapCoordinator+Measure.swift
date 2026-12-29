import MapLibre
import UIKit

extension MapCoordinator {
    func measurementDidChange(in mapView: MLNMapView) {
        drawMeasurement(in: mapView, reportsTarget: false)
        guard measureReference != nil else { return }
        let target = mapView.crosshairCoordinate(beside: coveredSides)
        // State mustn't change during a SwiftUI update
        DispatchQueue.main.async { [weak self] in self?.events?.measureTarget(target) }
    }

    func drawMeasurement(in mapView: MLNMapView, reportsTarget: Bool) {
        guard let reference = measureReference else {
            measureView.isHidden = true
            return
        }
        if measureView.superview !== mapView {
            measureView.frame = mapView.bounds
            measureView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            mapView.addSubview(measureView)
        }
        measureView.isHidden = false
        let target = mapView.crosshairCoordinate(beside: coveredSides)
        let circle: [CGPoint]? = showsMeasureCircle
            ? Geodesy.circle(center: reference, radius: Geodesy.distance(reference, target)).map { mapView.convert($0, toPointTo: measureView) }
            : nil
        measureView.update(
            reference: mapView.convert(reference, toPointTo: measureView),
            target: mapView.room.crosshair(beside: coveredSides),
            circle: circle
        )
        if reportsTarget { events?.measureTarget(target) }
    }
}
