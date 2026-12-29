import CoreGraphics
import Testing
@testable import towerbird

struct BasemapColumnsTests {
    @Test(arguments: [80, 120] as [CGFloat])
    func theNextStyleIsCutOffAtTheEdgeInEveryWidth(narrowest: CGFloat) {
        for rowWidth in stride(from: CGFloat(340), through: 440, by: 1) {
            let column = BasemapColumns.width(in: rowWidth, narrowest: narrowest, count: 6)
            #expect(column >= narrowest, "\(rowWidth)")
            let visible = (rowWidth - BasemapColumns.margin) / (column + BasemapColumns.spacing)
            let cut = visible - visible.rounded(.down)
            #expect((0.2...0.75).contains(cut), "\(rowWidth) shows \(cut) of the next one")
        }
    }
}
