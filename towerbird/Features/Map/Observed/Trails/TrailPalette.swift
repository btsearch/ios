import Foundation

enum TrailPalette {
    static let levelBucketDB = 10
    static let squareOpacity = 0.85

    private static let lightLevels: [UInt32] = [0xD13F45, 0xC95D00, 0xA87F00, 0x2E9A45, 0x0D6B3E]
    private static let darkLevels: [UInt32] = [0xE5484D, 0xF2890D, 0xF7BE1D, 0x6EE07E, 0x1E9E55]

    static let levelCount = lightLevels.count

    static func levels(isDark: Bool) -> [UInt32] {
        isDark ? darkLevels : lightLevels
    }

    static func lowestDBm(_ rat: Rat) -> Int {
        rat == .lte || rat == .nr ? -125 : -120
    }

    static func cutsDBm(_ rat: Rat) -> [Int] {
        switch rat {
        case .nr, .lte: [-115, -105, -95, -85]
        case .gsm: [-100, -90, -80, -70]
        case .umts, .cdma, .iot, .other: [-120, -100, -80, -60]
        }
    }

    static func stops(_ rat: Rat) -> [Int] {
        cutsDBm(rat).map { ($0 - lowestDBm(rat)) / levelBucketDB + 1 }
    }

    static let readingBuckets: [(fewest: Int, alpha: Double)] = [(1, 0.35), (10, 0.65), (50, 0.95)]

    static func myTrail(isDark: Bool) -> UInt32 {
        isDark ? 0x9085E9 : 0x6250D6
    }

    static var readingLabels: [String] {
        readingBuckets.indices.map { index in
            let fewest = readingBuckets[index].fewest
            guard index + 1 < readingBuckets.count else { return "\(fewest)+" }
            return "\(fewest)-\(readingBuckets[index + 1].fewest - 1)"
        }
    }
}
