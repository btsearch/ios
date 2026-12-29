import SwiftUI

enum TrailScale {
    static let gap: CGFloat = 2

    static func border(_ index: Int, width: CGFloat) -> CGFloat {
        let count = CGFloat(TrailPalette.levelCount)
        let swatch = (width - gap * (count - 1)) / count
        return CGFloat(index) * swatch + CGFloat(index - 1) * gap + gap / 2
    }
}

struct TrailSwatches: View {
    let height: CGFloat
    let isDark: Bool

    var body: some View {
        HStack(spacing: TrailScale.gap) {
            ForEach(Array(TrailPalette.levels(isDark: isDark).enumerated()), id: \.offset) { _, level in
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Color(uiColor: UIColor(hex: level)))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

struct TrailReadingSwatches: View {
    let height: CGFloat
    let isDark: Bool

    var body: some View {
        let base = UIColor(hex: TrailPalette.myTrail(isDark: isDark))
        HStack(spacing: TrailScale.gap) {
            ForEach(Array(zip(TrailPalette.readingLabels, TrailPalette.readingBuckets).enumerated()), id: \.offset) { _, bucket in
                VStack(spacing: 2) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous)
                        .fill(Color(uiColor: base).opacity(bucket.1.alpha))
                        .frame(height: height)
                    Text(verbatim: bucket.0)
                        .monospacedDigit()
                        .lineLimit(1)
                        .fixedSize()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .accessibilityHidden(true)
    }
}

struct TrailCutValues: View {
    private static let widestCut = "-000"

    var metric = CoverageMetric.level
    let rat: Rat

    var body: some View {
        Text(verbatim: Self.widestCut)
            .hidden()
            .frame(maxWidth: .infinity)
            .overlay {
                GeometryReader { geometry in
                    ForEach(Array(metric.cuts(rat).enumerated()), id: \.offset) { index, cut in
                        Text(verbatim: cut.formatted())
                            .fixedSize()
                            .position(x: TrailScale.border(index + 1, width: geometry.size.width), y: geometry.size.height / 2)
                    }
                }
            }
            .monospacedDigit()
            .lineLimit(1)
    }
}

extension TrailsNote {
    var shortText: String {
        switch self {
        case .zoomedOut: String(localized: "Zoom in to see trails")
        case .isPrivate: String(localized: "Not public in this country")
        case .failed: String(localized: "Couldn't load trails")
        case .noneHere: String(localized: "No trails here yet")
        }
    }
}
