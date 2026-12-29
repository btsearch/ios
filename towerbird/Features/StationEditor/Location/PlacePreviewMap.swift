import CoreLocation
import SwiftUI

struct PlacePreviewMap: View {
    let current: CLLocationCoordinate2D?
    let moved: CLLocationCoordinate2D?
    let brand: OperatorBrand

    private static let previewSpan: CLLocationDistance = 900

    var body: some View {
        if let center = moved ?? current {
            StillMap { MapFrame(around: center, meters: Self.previewSpan, in: $0) } overlay: { frame in
                if let current {
                    Circle()
                        .fill(brand.color)
                        .frame(width: 14, height: 14)
                        .overlay { Circle().stroke(.white, lineWidth: 2.5) }
                        .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                        .position(frame.point(of: current))
                }
                if let moved {
                    PulsingPlaceDot()
                        .position(frame.point(of: moved))
                }
            }
            .accessibilityHidden(true)
        } else {
            Rectangle()
                .fill(Color(uiColor: .tertiarySystemFill))
        }
    }
}

private struct PulsingPlaceDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                Circle()
                    .fill(Color.blue.opacity(0.35))
                    .scaleEffect(isPulsing ? 1 : 0.35)
                    .opacity(isPulsing ? 0 : 1)
                    .animation(.easeOut(duration: 1.6).repeatForever(autoreverses: false), value: isPulsing)
            }
            Circle()
                .fill(Color.blue)
                .frame(width: 14, height: 14)
                .overlay { Circle().stroke(.white, lineWidth: 3) }
                .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
        }
        .frame(width: 44, height: 44)
        .onAppear { isPulsing = true }
    }
}
