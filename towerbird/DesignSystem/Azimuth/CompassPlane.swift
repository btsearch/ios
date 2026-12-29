import SwiftUI

enum CompassPlane {
    static func point(bearing: Double, distance: CGFloat, from center: CGPoint) -> CGPoint {
        let radians = angle(bearing).radians
        return CGPoint(x: center.x + cos(radians) * distance, y: center.y + sin(radians) * distance)
    }

    static func wedge(center: CGPoint, radius: CGFloat, bearing: Double, spread: Double) -> Path {
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: angle(bearing - spread / 2), endAngle: angle(bearing + spread / 2), clockwise: false)
        path.closeSubpath()
        return path
    }

    private static func angle(_ bearing: Double) -> Angle {
        .degrees(bearing - 90)
    }
}
