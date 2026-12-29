import CoreLocation
import MapLibre
import UIKit

final class SearchPointAnnotation: MLNPointAnnotation {}

extension MLNMapView {
    func moveSearchMarker(_ marker: inout SearchPointAnnotation?, to point: CLLocationCoordinate2D?) {
        let shown = marker?.coordinate
        guard !shown.isSame(as: point) else { return }
        if let marker { removeAnnotation(marker) }
        marker = point.map { coordinate in
            let annotation = SearchPointAnnotation()
            annotation.coordinate = coordinate
            return annotation
        }
        if let marker { addAnnotation(marker) }
    }
}

final class PulseMarkerView: MLNAnnotationView {
    static let reuseID = "pulse"
    private static let size = CGSize(width: 44, height: 44)
    private static let dotSide: CGFloat = 16

    private let ring = CALayer()
    private let dot = CALayer()

    static func make() -> PulseMarkerView {
        let view = PulseMarkerView(reuseIdentifier: reuseID)
        view.frame = CGRect(origin: .zero, size: size)
        view.isEnabled = false
        view.scalesWithViewingDistance = false
        view.accessibilityLabel = String(localized: "Search result")
        view.addPulse()
        return view
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil { startPulsing() }
    }

    private func addPulse() {
        ring.frame = CGRect(origin: .zero, size: Self.size)
        ring.cornerRadius = Self.size.width / 2
        layer.addSublayer(ring)
        dot.frame = CGRect(x: (Self.size.width - Self.dotSide) / 2, y: (Self.size.height - Self.dotSide) / 2, width: Self.dotSide, height: Self.dotSide)
        dot.cornerRadius = Self.dotSide / 2
        dot.borderWidth = 3
        dot.borderColor = UIColor.white.cgColor
        dot.shadowColor = UIColor.black.cgColor
        dot.shadowOpacity = 0.3
        dot.shadowRadius = 2
        dot.shadowOffset = CGSize(width: 0, height: 1)
        layer.addSublayer(dot)
        applyColors()
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: PulseMarkerView, _: UITraitCollection) in
            view.applyColors()
        }
    }

    private func applyColors() {
        let blue = UIColor.systemBlue.resolvedColor(with: traitCollection)
        ring.backgroundColor = blue.withAlphaComponent(0.35).cgColor
        dot.backgroundColor = blue.cgColor
    }

    private func startPulsing() {
        ring.removeAllAnimations()
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 0.35
        scale.toValue = 1
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 1.6
        group.repeatCount = .infinity
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        // Core Animation would otherwise drop it when the app goes to the background
        group.isRemovedOnCompletion = false
        ring.add(group, forKey: "pulse")
    }
}
