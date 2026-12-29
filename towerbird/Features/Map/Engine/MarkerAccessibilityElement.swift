import UIKit

final class MarkerAccessibilityElement: UIAccessibilityElement {
    private let activate: () -> Void

    private static let side: CGFloat = 28

    init(in container: UIView, at point: CGPoint, label: String, activate: @escaping () -> Void) {
        self.activate = activate
        super.init(accessibilityContainer: container)
        accessibilityLabel = label
        accessibilityTraits = .button
        accessibilityFrameInContainerSpace = CGRect(x: point.x - Self.side / 2, y: point.y - Self.side / 2, width: Self.side, height: Self.side)
    }

    override func accessibilityActivate() -> Bool {
        activate()
        return true
    }
}
