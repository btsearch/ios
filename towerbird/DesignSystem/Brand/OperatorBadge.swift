import SwiftUI

struct LogoTopKey: PreferenceKey {
    static let defaultValue: Anchor<CGPoint>? = nil

    static func reduce(value: inout Anchor<CGPoint>?, nextValue: () -> Anchor<CGPoint>?) {
        value = value ?? nextValue()
    }
}

struct OperatorBadge: View {
    let brand: OperatorBrand
    let size: CGFloat
    var reportsLogoTop = false

    @Environment(\.displayScale) private var displayScale
    @Environment(\.imagePipeline) private var pipeline

    var body: some View {
        PipelineImage(request: Self.logoRequest(for: brand, size: size, scale: displayScale), animation: .easeOut(duration: 0.15)) { phase in
            ZStack {
                if case let .loaded(logo) = phase {
                    Image(uiImage: logo)
                        .resizable()
                        .scaledToFit()
                        .clipShape(.rect(cornerRadius: shape?.fillsSquare == true ? size * 0.1 : 0, style: .continuous))
                        .transition(.opacity)
                } else {
                    RoundedRectangle(cornerRadius: tileRadius, style: .continuous)
                        .fill(brand.color)
                    Text(glyph)
                        .font(.system(size: size * 0.48, weight: .heavy, design: .rounded))
                        .foregroundStyle(.white)
                }
            }
            .anchorPreference(key: LogoTopKey.self, value: .unitPoint(UnitPoint(x: 0.5, y: emptyTop(in: phase)))) { reportsLogoTop ? $0 : nil }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    static func logoRequest(for brand: OperatorBrand, size: CGFloat, scale: CGFloat) -> ImagePipeline.Request? {
        brand.logoURL.map { .logo($0, fitting: CGSize(width: size, height: size), scale: scale) }
    }

    private var tileRadius: CGFloat { size * 0.27 }

    private var glyph: String {
        brand.isOther ? "•" : String(brand.displayName.prefix(1)).uppercased()
    }

    private func emptyTop(in phase: ImagePhase) -> CGFloat {
        guard case .loaded = phase else { return 0 }
        return shape?.topInsetFraction ?? 0
    }

    private var shape: LogoShape? { brand.logoURL.flatMap(pipeline.logoShape) }
}
