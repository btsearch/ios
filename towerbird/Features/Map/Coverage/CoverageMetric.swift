enum CoverageMetric: String, CaseIterable, Codable, Sendable {
    case level, sinr

    private static let sinrCutsDB = [0, 5, 15, 20]
    private static let sinrBucketDB = 5

    static let sinrStops = sinrCutsDB.map { $0 / sinrBucketDB + 1 }

    var name: String {
        switch self {
        case .level: "RSRP"
        case .sinr: "SINR"
        }
    }

    static func offered(for rat: Rat) -> [CoverageMetric] {
        rat == .lte || rat == .nr ? allCases : [.level]
    }

    func cuts(_ rat: Rat) -> [Int] {
        switch self {
        case .level: TrailPalette.cutsDBm(rat)
        case .sinr: Self.sinrCutsDB
        }
    }

    func color(of value: Double, rat: Rat, isDark: Bool) -> UInt32 {
        TrailPalette.levels(isDark: isDark)[cuts(rat).count { Double($0) <= value }]
    }

    func value(of level: MeasuredCell.Geometry.Level) -> Double? {
        switch self {
        case .level: level.meanDbm
        case .sinr: level.meanSinrDb
        }
    }
}
