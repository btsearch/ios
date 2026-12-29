import Foundation
import Testing
@testable import towerbird

struct CoveragePaintTests {
    private static func fillColor(_ colorIndexes: [Int: Int?]) -> [Any] {
        let squares = CoverageSquares(tileJSON: URL(filePath: "/tilejson"), attempt: 0, colorIndexes: colorIndexes, picked: nil)
        return CoveragePaint.fillColor(squares, isDark: false)
    }

    @Test
    func squaresWithoutAnyCellAreClearSinceAMatchNeedsABranch() {
        #expect(Self.fillColor([10: 0]).first as? String == "match")

        let color = Self.fillColor([:])
        #expect(color.first as? String == "rgba")
        #expect(color.last as? Int == 0)
    }
}
