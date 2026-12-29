enum CoveragePaint {
    enum Key {
        static let cell = "observedCellId"
        static let level = "level"
        static let sinr = "sinr"
    }

    private static let lowestLevelAlpha = 0.18
    private static let levelAlphaStep = 0.1
    private static let highestLevel = 7
    private static let clear: [Any] = ["rgba", 0, 0, 0, 0]

    static func fillColor(_ squares: CoverageSquares, isDark: Bool) -> [Any] {
        guard let picked = squares.picked else { return cellColors(squares.colorIndexes, isDark: isDark) }
        switch picked.metric {
        case .level: return TrailsPaint.levelSteps(picked.rat, colors: TrailPalette.levels(isDark: isDark))
        case .sinr: return sinrSteps(isDark: isDark)
        }
    }

    static func opacity(_ squares: CoverageSquares) -> Double {
        squares.picked == nil ? 1 : TrailPalette.squareOpacity
    }

    private static func cellColors(_ indexes: [Int: Int?], isDark: Bool) -> [Any] {
        guard !indexes.isEmpty else { return clear }
        let highestAlpha = lowestLevelAlpha + Double(highestLevel) * levelAlphaStep
        let stops = indexes.sorted { $0.key < $1.key }.flatMap { id, index -> [Any] in
            let color = CoveragePalette.direction(index, isDark: isDark)
            let ramp: [Any] = ["interpolate", ["linear"], ["get", Key.level], 0, MapLibreColor.rgba(color, alpha: lowestLevelAlpha), highestLevel, MapLibreColor.rgba(color, alpha: highestAlpha)]
            return [id, ramp]
        }
        return ["match", ["get", Key.cell]] + stops + [clear]
    }

    // A square's SINR is a bucket, 0 for everything under the first cut
    private static func sinrSteps(isDark: Bool) -> [Any] {
        let colors = TrailPalette.levels(isDark: isDark)
        let stops = zip(CoverageMetric.sinrStops, colors.dropFirst()).flatMap { [$0, MapLibreColor.rgba($1)] as [Any] }
        let steps: [Any] = ["step", ["get", Key.sinr], MapLibreColor.rgba(colors[0])] + stops
        let missing = MapLibreColor.rgba(CoveragePalette.noSinr(isDark: isDark), alpha: CoveragePalette.noSinrOpacity / TrailPalette.squareOpacity)
        return ["case", ["has", Key.sinr], steps, missing]
    }
}
