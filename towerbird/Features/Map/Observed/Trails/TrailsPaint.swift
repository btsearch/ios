import Foundation

enum TrailsPaint {
    enum Filter {
        case everything
        case nothing
        case only(NSPredicate)
    }

    enum Key {
        static let rat = "rat"
        static let level = "level"
        static let bandID = "bandId"
        static let samples = "samples"
    }

    private static let unknownRatScale = Rat.umts

    static func levelColor(isDark: Bool) -> [Any] {
        let colors = TrailPalette.levels(isDark: isDark)
        let byRat = Rat.known.flatMap { [$0.rawValue, levelSteps($0, colors: colors)] as [Any] }
        return ["match", ["get", Key.rat]] + byRat + [levelSteps(unknownRatScale, colors: colors)]
    }

    static func filter(rats: [Rat], bands: TrailBands?) -> Filter {
        var parts: [NSPredicate] = []
        if !rats.isEmpty {
            parts.append(NSPredicate(format: "%K IN %@", Key.rat, rats.map(\.rawValue) as NSArray))
        }
        if let bands {
            var anyOf: [NSPredicate] = []
            if !bands.bandIDs.isEmpty { anyOf.append(NSPredicate(format: "%K IN %@", Key.bandID, bands.bandIDs as NSArray)) }
            if bands.includesUnknown { anyOf.append(NSPredicate(format: "%K == nil", Key.bandID)) }
            switch anyOf.count {
            case 0: return .nothing
            case 1: parts.append(anyOf[0])
            default: parts.append(NSCompoundPredicate(orPredicateWithSubpredicates: anyOf))
            }
        }
        switch parts.count {
        case 0: return .everything
        case 1: return .only(parts[0])
        default: return .only(NSCompoundPredicate(andPredicateWithSubpredicates: parts))
        }
    }

    static func readingsColor(isDark: Bool) -> [Any] {
        let base = TrailPalette.myTrail(isDark: isDark)
        let buckets = TrailPalette.readingBuckets
        let stops = buckets.dropFirst().flatMap { [$0.fewest, MapLibreColor.rgba(base, alpha: $0.alpha)] as [Any] }
        return ["step", ["get", Key.samples], MapLibreColor.rgba(base, alpha: buckets[0].alpha)] + stops
    }

    static func levelSteps(_ rat: Rat, colors: [UInt32]) -> [Any] {
        let stops = zip(TrailPalette.stops(rat), colors.dropFirst()).flatMap { [$0, MapLibreColor.rgba($1)] as [Any] }
        return ["step", ["get", Key.level], MapLibreColor.rgba(colors[0])] + stops
    }
}
