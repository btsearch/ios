import Testing
@testable import towerbird

struct CoverageMetricTests {
    @Test
    func aValueOnACutTakesTheColorAboveIt() {
        let colors = TrailPalette.levels(isDark: false)
        let bySinr = [-0.1, 0, 5, 14.9, 15, 20].map { CoverageMetric.sinr.color(of: $0, rat: .lte, isDark: false) }
        #expect(bySinr == [colors[0], colors[1], colors[2], colors[2], colors[3], colors[4]])
        #expect(CoverageMetric.level.color(of: -95, rat: .nr, isDark: true) == TrailPalette.levels(isDark: true)[3])
    }

    @Test
    func sinrSquaresAndTheChartChangeColorAtTheSameValues() {
        let colors = TrailPalette.levels(isDark: false)
        for bucket in 0...6 {
            let fromTile = colors[CoverageMetric.sinrStops.count { $0 <= bucket }]
            #expect(CoverageMetric.sinr.color(of: Double(bucket - 1) * 5, rat: .lte, isDark: false) == fromTile)
        }
    }
}
