import CoreLocation
import CoreText
import SwiftUI

struct StationHeroMap: View {
    struct Estimate {
        let ring: MarkerImage
        let radiusMeters: Int?
        let spreads: [Int: Double]
    }

    let coordinate: CLLocationCoordinate2D
    let directions: Set<Azimuth>
    let brand: OperatorBrand
    let ring: MarkerRing
    var estimate: Estimate?

    static let height: CGFloat = 290
    private static let regionMeters: CLLocationDistance = 280
    // Clear of the bar above and the fade below
    private static let verticalInset: CGFloat = 110
    private static let wedgeSpread: Double = 36
    private static let wedgeRadius: Double = 300
    private static let wedgeInnerRadius: Double = 35
    private static let omniRadius: Double = 130
    private static let minimumLabelGap = 30
    private static let dotDiameter: CGFloat = 14
    private static let estimatedWedgeLength: Double = 82
    private static let estimatedWedgeInset: Double = 18
    private static let estimatedCircleShare = 0.55
    private static let estimatedMinimumReach: Double = 100

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        StillMap { mapFrame(in: $0) } overlay: { frame in
            let mast = frame.point(of: coordinate)
            let innerRadius = estimate == nil ? Self.wedgeInnerRadius : reach * Self.estimatedWedgeInset / Self.estimatedWedgeLength
            if let radius = estimate?.radiusMeters {
                frame.path(through: Geodesy.circle(center: coordinate, radius: Double(radius)))
                    .fill(brand.color.opacity(0.1))
                    .stroke(brand.color.opacity(0.7), lineWidth: 1.5)
            }
            ForEach(sortedAzimuths, id: \.self) { azimuth in
                let halfSpread = spread(of: azimuth) / 2
                sector(frame.path(through: Geodesy.wedge(center: coordinate, radius: reach, from: Double(azimuth) - halfSpread, to: Double(azimuth) + halfSpread, inner: innerRadius)))
            }
            if directions.contains(.omni) {
                sector(frame.path(through: Geodesy.circle(center: coordinate, radius: Self.omniRadius)))
            }
            ForEach(labelledAzimuths, id: \.self) { azimuth in
                azimuthLabel(.degrees(azimuth))
                    .position(frame.point(of: Geodesy.destination(from: coordinate, distance: reach * AzimuthLabelStyle.positionAlongWedge, bearing: Double(azimuth))))
            }
            if directions.contains(.omni) {
                azimuthLabel(.omni)
                    .padding(.bottom, Self.dotDiameter / 2 + 3)
                    .fixedSize()
                    .frame(height: 0, alignment: .bottom)
                    .position(mast)
            }
            if let estimate {
                Image(uiImage: MarkerRenderer.shared.image(estimate.ring, traits: UITraitCollection(displayScale: displayScale)))
                    .position(mast)
            } else {
                Circle()
                    .fill(brand.color)
                    .frame(width: Self.dotDiameter, height: Self.dotDiameter)
                    .overlay { Circle().stroke(Color(uiColor: ring.color), lineWidth: 2.5) }
                    .shadow(color: .black.opacity(0.3), radius: 2, y: 1)
                    .position(mast)
            }
        }
        .accessibilityHidden(true)
    }

    private func mapFrame(in size: CGSize) -> MapFrame {
        guard estimate != nil else {
            return MapFrame(around: coordinate, meters: Self.regionMeters, in: size, verticalInset: Self.verticalInset)
        }
        return MapFrame(around: coordinate, meters: reach * 2, in: size, verticalInset: size.height / 2 - CGFloat(Self.estimatedWedgeLength))
    }

    private var reach: Double {
        guard let radius = estimate?.radiusMeters else { return Self.wedgeRadius }
        return max(Double(radius) / Self.estimatedCircleShare, Self.estimatedMinimumReach)
    }

    private func spread(of azimuth: Int) -> Double {
        estimate?.spreads[azimuth] ?? Self.wedgeSpread
    }

    private func sector(_ path: Path) -> some View {
        path
            .fill(brand.color.opacity(estimate == nil ? 0.28 : 0.2))
            .stroke(brand.color, lineWidth: 1.5)
    }

    private var sortedAzimuths: [Int] {
        directions.compactMap(\.degrees).sorted()
    }

    private var labelledAzimuths: [Int] {
        var kept: [Int] = []
        for azimuth in sortedAzimuths {
            let isClear = kept.allSatisfy { Azimuth.turn(from: azimuth, to: $0) >= Self.minimumLabelGap }
            if isClear { kept.append(azimuth) }
        }
        return kept
    }

    private func azimuthLabel(_ azimuth: Azimuth) -> some View {
        Text(verbatim: azimuth.degreesLabel)
            .font(Font(AzimuthLabelStyle.baseFont as CTFont))
            .foregroundStyle(Color(uiColor: .label))
            .shadow(color: Color(uiColor: .systemBackground), radius: AzimuthLabelStyle.haloRadius)
    }
}
