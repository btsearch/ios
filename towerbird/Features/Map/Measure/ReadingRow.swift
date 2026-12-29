import SwiftUI

struct ReadingRow: Layout {
    let crosshairOffset: CGFloat

    private static let gap: CGFloat = 12
    private static let lineSpacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = sizes(of: subviews, in: proposal.width)
        let width = proposal.width ?? sizes.map(\.width).max() ?? 0
        return CGSize(width: width, height: isOneRow(sizes, in: width) ? sizes.map(\.height).max() ?? 0 : sizes.map(\.height).reduce(Self.lineSpacing, +))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = sizes(of: subviews, in: bounds.width)
        subviews[0].place(at: CGPoint(x: bounds.minX, y: bounds.maxY), anchor: .bottomLeading, proposal: ProposedViewSize(sizes[0]))
        guard subviews.count > 1 else { return }
        let x = bounds.minX + readingStart(sizes[1].width, in: bounds.width)
        let y = isOneRow(sizes, in: bounds.width) ? bounds.maxY : bounds.maxY - sizes[0].height - Self.lineSpacing
        subviews[1].place(at: CGPoint(x: x, y: y), anchor: .bottomLeading, proposal: ProposedViewSize(sizes[1]))
    }

    private func sizes(of subviews: Subviews, in width: CGFloat?) -> [CGSize] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
    }

    private func isOneRow(_ sizes: [CGSize], in width: CGFloat) -> Bool {
        sizes.count < 2 || sizes[0].width + Self.gap <= readingStart(sizes[1].width, in: width)
    }

    private func readingStart(_ readingWidth: CGFloat, in width: CGFloat) -> CGFloat {
        max(min(width / 2 + crosshairOffset - readingWidth / 2, width - readingWidth), 0)
    }
}
