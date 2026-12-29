import UIKit

final class MeasureOverlayView: UIView {
    private let circleLayer = CAShapeLayer()
    private let lineLayer = CAShapeLayer()
    private let dotLayer = CAShapeLayer()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        circleLayer.fillColor = MeasureStyle.color.withAlphaComponent(0.08).cgColor
        circleLayer.strokeColor = MeasureStyle.color.cgColor
        circleLayer.lineWidth = 2
        lineLayer.fillColor = nil
        lineLayer.strokeColor = MeasureStyle.color.cgColor
        lineLayer.lineWidth = 2.5
        lineLayer.lineCap = .round
        lineLayer.lineDashPattern = [6, 4]
        dotLayer.fillColor = MeasureStyle.color.cgColor
        dotLayer.strokeColor = UIColor.white.cgColor
        dotLayer.lineWidth = 2
        [circleLayer, lineLayer, dotLayer].forEach(layer.addSublayer)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(reference: CGPoint, target: CGPoint, circle: [CGPoint]?) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let line = UIBezierPath()
        line.move(to: reference)
        line.addLine(to: target)
        lineLayer.path = line.cgPath
        if let circle, let first = circle.first {
            let ring = UIBezierPath()
            ring.move(to: first)
            circle.dropFirst().forEach(ring.addLine(to:))
            ring.close()
            circleLayer.path = ring.cgPath
        } else {
            circleLayer.path = nil
        }
        dotLayer.path = UIBezierPath(ovalIn: CGRect(x: reference.x - 6, y: reference.y - 6, width: 12, height: 12)).cgPath
        CATransaction.commit()
    }
}
