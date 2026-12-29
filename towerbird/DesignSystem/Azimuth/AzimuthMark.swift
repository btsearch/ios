import SwiftUI

struct AzimuthMark: View {
    let azimuth: Azimuth
    let color: Color

    private static let size: CGFloat = 18
    private static let spread: Double = 40

    var body: some View {
        Canvas { context, canvas in
            let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
            let radius = canvas.width / 2 - 1
            context.stroke(Path(ellipseIn: CGRect(x: 1, y: 1, width: radius * 2, height: radius * 2)), with: .color(Color.secondary.opacity(0.6)), lineWidth: 1)
            if let azimuth = azimuth.degrees {
                context.fill(CompassPlane.wedge(center: center, radius: radius, bearing: Double(azimuth), spread: Self.spread), with: .color(color))
            } else {
                let inner = radius * 0.55
                context.stroke(Path(ellipseIn: CGRect(x: center.x - inner, y: center.y - inner, width: inner * 2, height: inner * 2)), with: .color(color), lineWidth: 1.5)
            }
        }
        .frame(width: Self.size, height: Self.size)
        .accessibilityHidden(true)
    }
}
