import SwiftUI

struct LayerGrid: Layout {
    let widestWord: CGFloat

    private static let nameGap: CGFloat = 2
    private static let lineSpacing: CGFloat = 12

    static func widestWord(in names: [String], textSize: DynamicTypeSize, isBold: Bool) -> CGFloat {
        let traits = UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(textSize))
        let size = UIFont.preferredFont(forTextStyle: .caption1, compatibleWith: traits).pointSize
        let font = UIFont.systemFont(ofSize: size, weight: isBold ? .bold : .medium)
        let words = names.flatMap { $0.split(separator: " ") }
        return words.map { NSString(string: String($0)).size(withAttributes: [.font: font]).width.rounded(.up) }.max() ?? 0
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = width(for: proposal, count: subviews.count)
        let heights = lineHeights(in: width, subviews: subviews)
        return CGSize(width: width, height: heights.reduce(0, +) + Self.lineSpacing * CGFloat(max(heights.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let columns = columns(in: bounds.width, count: subviews.count)
        let columnWidth = bounds.width / CGFloat(columns)
        var y = bounds.minY
        for (line, height) in lineHeights(in: bounds.width, subviews: subviews).enumerated() {
            for column in 0..<columns {
                let index = line * columns + column
                guard index < subviews.count else { break }
                subviews[index].place(
                    at: CGPoint(x: bounds.minX + (CGFloat(column) + 0.5) * columnWidth, y: y),
                    anchor: .top,
                    proposal: ProposedViewSize(width: columnWidth, height: nil)
                )
            }
            y += height + Self.lineSpacing
        }
    }

    private func width(for proposal: ProposedViewSize, count: Int) -> CGFloat {
        guard let width = proposal.width, width.isFinite else { return CGFloat(count) * (widestWord + Self.nameGap) }
        return width
    }

    private func columns(in width: CGFloat, count: Int) -> Int {
        let fitting = Int((width + Self.nameGap) / (widestWord + Self.nameGap))
        guard fitting < count else { return max(count, 1) }
        let evenLines = (count + 1) / 2
        return max(min(fitting, evenLines), 1)
    }

    private func lineHeights(in width: CGFloat, subviews: Subviews) -> [CGFloat] {
        let columns = columns(in: width, count: subviews.count)
        let column = ProposedViewSize(width: width / CGFloat(columns), height: nil)
        return stride(from: 0, to: subviews.count, by: columns).map { start in
            subviews[start..<min(start + columns, subviews.count)].map { $0.sizeThatFits(column).height }.max() ?? 0
        }
    }
}
