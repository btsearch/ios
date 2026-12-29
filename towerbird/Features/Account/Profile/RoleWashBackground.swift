import SwiftUI

struct RoleWashBackground: View {
    let role: String?

    private static let angle = 115 * Double.pi / 180
    private static let neutral = Color.dynamic(light: 0x636A6D, dark: 0x8F9597)

    var body: some View {
        ZStack {
            Color(uiColor: .secondarySystemGroupedBackground)
            GeometryReader { proxy in
                let points = Self.cornerReachingEndpoints(in: proxy.size)
                LinearGradient(
                    stops: [
                        .init(color: color.opacity(startOpacity), location: 0),
                        .init(color: color.opacity(midOpacity), location: 0.34),
                        .init(color: color.opacity(0), location: 0.7)
                    ],
                    startPoint: points.start,
                    endPoint: points.end
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    private var style: RoleStyle? { RoleStyle(role) }

    private var color: Color { style?.tint ?? Self.neutral }

    private var startOpacity: Double { style == nil ? 0.12 : 0.14 }

    private var midOpacity: Double { style == .editor ? 0.06 : 0.05 }

    private static func cornerReachingEndpoints(in size: CGSize) -> (start: UnitPoint, end: UnitPoint) {
        guard size.width > 0, size.height > 0 else { return (.topLeading, .bottomTrailing) }
        let dx = sin(angle)
        let dy = -cos(angle)
        let half = (abs(size.width * dx) + abs(size.height * dy)) / 2
        let start = CGPoint(x: size.width / 2 - dx * half, y: size.height / 2 - dy * half)
        let end = CGPoint(x: size.width / 2 + dx * half, y: size.height / 2 + dy * half)
        return (
            UnitPoint(x: start.x / size.width, y: start.y / size.height),
            UnitPoint(x: end.x / size.width, y: end.y / size.height)
        )
    }
}
