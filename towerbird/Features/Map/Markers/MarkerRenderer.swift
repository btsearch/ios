import UIKit

@MainActor
final class MarkerRenderer {
    static let shared = MarkerRenderer()

    private let cache = NSCache<CacheKey<Request>, UIImage>()

    private static let frameSelectionPadding: CGFloat = 7
    private static let frameSelectionCornerRadius: CGFloat = 6
    private static let frameCornerRadius: CGFloat = 2
    private static let darkFrameHalo = UIColor(hex: 0x16181C)
    private static let dotDiameter: CGFloat = 22
    private static let selectedDotDiameter: CGFloat = 34
    private static let dotBorder: CGFloat = 2.5
    private static let selectedDotBorder: CGFloat = 3
    private static let selectedDotHalo: CGFloat = 6
    private static let dotPadding: CGFloat = 5
    private static let pieSide: CGFloat = 34
    private static let pieFillRadius: CGFloat = 13.5
    private static let pieRingRadius: CGFloat = 15
    private static let pieRingWidth: CGFloat = 4
    private static let estimatedRingSide: CGFloat = 40
    private static let estimatedRingRadius: CGFloat = 14
    private static let estimatedRingHalo: CGFloat = 7
    private static let estimatedRingLine: CGFloat = 4
    private static let estimatedRingDash: [CGFloat] = [5, 3.8]

    private init() {
        cache.countLimit = 600
    }

    func removeAll() {
        cache.removeAllObjects()
    }

    func image(_ marker: MarkerImage, traits: UITraitCollection) -> UIImage {
        var traits = traits
        if case let .frame(_, _, isDark) = marker {
            traits = traits.modifyingTraits { $0.userInterfaceStyle = isDark ? .dark : .light }
        }
        let key = CacheKey(Request(marker: marker, style: traits.userInterfaceStyle, scale: traits.displayScale))
        if let cached = cache.object(forKey: key) { return cached }
        let image = switch marker {
        case let .pie(colors, ring): drawPie(colors, ring: ring, traits: traits)
        case let .frame(colors, look, _): drawFrame(colors, look: look, traits: traits)
        case let .dot(colors, ring, isSelected): drawDot(colors, ring: ring, isSelected: isSelected, traits: traits)
        case let .estimatedRing(colors, isDashed): drawEstimatedRing(colors, isDashed: isDashed, traits: traits)
        }
        cache.setObject(image, forKey: key)
        return image
    }

    private func drawDot(_ colors: [UInt32], ring: MarkerRing, isSelected: Bool, traits: UITraitCollection) -> UIImage {
        let diameter = isSelected ? Self.selectedDotDiameter : Self.dotDiameter
        let border = isSelected ? Self.selectedDotBorder : Self.dotBorder
        let halo = isSelected ? Self.selectedDotHalo : 0
        let pad = Self.dotPadding + halo
        let side = diameter + pad * 2
        let center = CGPoint(x: side / 2, y: side / 2)
        let radius = diameter / 2

        return Self.render(side: side, traits: traits) { cg in
            if isSelected {
                UIColor.tintColor.resolvedColor(with: traits).withAlphaComponent(0.25).setFill()
                cg.fillEllipse(in: Self.circle(center, radius + halo))
            }
            cg.setShadow(offset: CGSize(width: 0, height: 1.5), blur: 4, color: UIColor.black.withAlphaComponent(0.3).cgColor)
            ring.color.setFill()
            cg.fillEllipse(in: Self.circle(center, radius))
            cg.setShadow(offset: .zero, blur: 0, color: nil)
            Self.fillSlices(colors, center: center, radius: radius - border)
        }
    }

    private func drawPie(_ colors: [UInt32], ring: MarkerRing, traits: UITraitCollection) -> UIImage {
        let side = Self.pieSide
        let center = CGPoint(x: side / 2, y: side / 2)
        return Self.render(side: side, traits: traits) { cg in
            Self.fillSlices(colors, center: center, radius: Self.pieFillRadius)
            ring.color.setStroke()
            cg.setLineWidth(Self.pieRingWidth)
            cg.strokeEllipse(in: Self.circle(center, Self.pieRingRadius))
        }
    }

    private func drawEstimatedRing(_ colors: [UInt32], isDashed: Bool, traits: UITraitCollection) -> UIImage {
        let side = Self.estimatedRingSide
        let center = CGPoint(x: side / 2, y: side / 2)
        let radius = Self.estimatedRingRadius
        return Self.render(side: side, traits: traits) { cg in
            UIColor.white.setStroke()
            cg.setLineWidth(Self.estimatedRingHalo)
            cg.strokeEllipse(in: Self.circle(center, radius))
            cg.setLineWidth(Self.estimatedRingLine)
            if isDashed { cg.setLineDash(phase: 0, lengths: Self.estimatedRingDash) }
            let sweep = CGFloat.pi * 2 / CGFloat(colors.count)
            for (index, color) in colors.enumerated() {
                let start = -CGFloat.pi / 2 + CGFloat(index) * sweep
                let arc = UIBezierPath(arcCenter: center, radius: radius, startAngle: start, endAngle: start + sweep, clockwise: true)
                cg.addPath(arc.cgPath)
                cg.setStrokeColor(UIColor(hex: color).cgColor)
                cg.strokePath()
            }
        }
    }

    private static func fillSlices(_ colors: [UInt32], center: CGPoint, radius: CGFloat) {
        UIColor(hex: colors[0]).setFill()
        UIBezierPath(ovalIn: circle(center, radius)).fill()
        let sweep = CGFloat.pi * 2 / CGFloat(colors.count)
        for index in colors.indices.dropFirst() {
            let start = -CGFloat.pi / 2 + CGFloat(index) * sweep
            let path = UIBezierPath()
            path.move(to: center)
            path.addArc(withCenter: center, radius: radius, startAngle: start, endAngle: start + sweep, clockwise: true)
            path.close()
            UIColor(hex: colors[index]).setFill()
            path.fill()
        }
    }

    private func drawFrame(_ colors: [UInt32], look: PlannedEMFFrameLook, traits: UITraitCollection) -> UIImage {
        let margin = look == .selected ? Self.frameSelectionPadding : look.halo / 2
        let side = (look.side + margin * 2).rounded(.up)
        let frame = CGRect(x: (side - look.side) / 2, y: (side - look.side) / 2, width: look.side, height: look.side)
        let path = Self.framePath(frame, cornerRadius: Self.frameCornerRadius)
        let perimeter = 4 * (look.side - 2 * Self.frameCornerRadius) + 2 * .pi * Self.frameCornerRadius
        let arc = perimeter / CGFloat(colors.count)
        let halo = (traits.userInterfaceStyle == .dark ? Self.darkFrameHalo : UIColor.white).withAlphaComponent(0.9)
        return Self.render(side: side, traits: traits) { cg in
            if look == .selected {
                UIColor.tintColor.resolvedColor(with: traits).withAlphaComponent(0.25).setFill()
                UIBezierPath(roundedRect: CGRect(x: 0, y: 0, width: side, height: side), cornerRadius: Self.frameSelectionCornerRadius).fill()
            }
            cg.addPath(path)
            cg.setStrokeColor(halo.cgColor)
            cg.setLineWidth(look.halo)
            cg.strokePath()
            cg.setLineWidth(look.line)
            for (index, color) in colors.enumerated() {
                if colors.count > 1 {
                    cg.setLineDash(phase: perimeter - arc * CGFloat(index), lengths: [arc, perimeter - arc])
                }
                cg.addPath(path)
                cg.setStrokeColor(UIColor(hex: color).cgColor)
                cg.strokePath()
            }
        }
    }

    private static func framePath(_ rect: CGRect, cornerRadius radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.minY), tangent2End: CGPoint(x: rect.maxX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.maxX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.maxY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.maxY), tangent2End: CGPoint(x: rect.minX, y: rect.minY), radius: radius)
        path.addArc(tangent1End: CGPoint(x: rect.minX, y: rect.minY), tangent2End: CGPoint(x: rect.midX, y: rect.minY), radius: radius)
        path.closeSubpath()
        return path
    }

    private static func render(side: CGFloat, traits: UITraitCollection, draw: (CGContext) -> Void) -> UIImage {
        let format = UIGraphicsImageRendererFormat(for: traits)
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { draw($0.cgContext) }
    }

    private static func circle(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private struct Request: Hashable {
        let marker: MarkerImage
        let style: UIUserInterfaceStyle
        let scale: CGFloat
    }
}
