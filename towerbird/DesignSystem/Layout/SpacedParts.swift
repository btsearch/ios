import SwiftUI

struct SpacedParts: Layout {
    private static let gap: CGFloat = 12
    private static let lineGap: CGFloat = 2

    private struct Item {
        var frame: CGRect
        let line: Int
        let proposal: ProposedViewSize
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        arrange(width: proposal.width ?? .infinity, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let items = arrange(width: bounds.width, subviews: subviews).items
        for (subview, item) in zip(subviews, items) {
            subview.place(at: CGPoint(x: bounds.minX + item.frame.minX, y: bounds.minY + item.frame.minY), proposal: item.proposal)
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> (items: [Item], size: CGSize) {
        // The parent rounds the bounds to pixels after measuring
        let limit = width + 0.5
        var items: [Item] = []
        var lineHeights: [CGFloat] = [0]
        var x: CGFloat = 0
        var y: CGFloat = 0
        var widest: CGFloat = 0
        var followsWrappedItem = false
        for subview in subviews {
            var proposal = ProposedViewSize.unspecified
            var size = subview.sizeThatFits(proposal)
            if x > 0, followsWrappedItem || x + size.width > limit {
                y += lineHeights[lineHeights.count - 1] + Self.lineGap
                x = 0
                lineHeights.append(0)
            }
            followsWrappedItem = size.width > limit
            if followsWrappedItem {
                proposal = ProposedViewSize(width: width, height: nil)
                size = subview.sizeThatFits(proposal)
            }
            let line = lineHeights.count - 1
            items.append(Item(frame: CGRect(origin: CGPoint(x: x, y: y), size: size), line: line, proposal: proposal))
            lineHeights[line] = max(lineHeights[line], size.height)
            x += size.width + Self.gap
            widest = max(widest, x - Self.gap)
        }
        for index in items.indices {
            items[index].frame.origin.y += (lineHeights[items[index].line] - items[index].frame.height) / 2
        }
        return (items, CGSize(width: widest, height: y + lineHeights[lineHeights.count - 1]))
    }
}
