import UIKit

enum AzimuthLabelStyle {
    static let positionAlongWedge = 0.55
    static let haloRadius: CGFloat = 1.5

    private static let baseSize: CGFloat = 11

    static var baseFont: UIFont {
        UIFontMetrics(forTextStyle: .caption2).scaledFont(for: .monospacedDigitSystemFont(ofSize: baseSize, weight: .semibold), maximumPointSize: baseSize + 4)
    }
}
