import Foundation

struct AntennaTable: Sendable {
    struct HeightLevel: Hashable, Sendable {
        let meters: Double
        let count: Int
    }

    struct Group: Identifiable, Sendable {
        let direction: Azimuth?
        let antennas: [Row]
        let frequencies: [Double]
        var id: Azimuth? { direction }
    }

    struct Row: Identifiable, Sendable {
        let id: Int
        let model: String?
        let manufacturer: String?
        let heightMeters: Double
        let totalEirpWatts: Double?
        let previousEirpWatts: Double?
        let isNew: Bool
        let lines: [BandLine]
    }

    struct BandLine: Identifiable, Sendable {
        let id: Int
        let clusters: [RatCluster]
        let measuredTilt: Double?
        let tiltRange: EMFAntennaReport.TiltRange?
        let previousTilts: [Double]
        let bandEirps: [BandEirp]
        var bandCount: Int { clusters.reduce(0) { $0 + $1.frequencies.count } }
    }

    struct RatCluster: Hashable, Sendable {
        let generation: String?
        var frequencies: [Double]
    }

    struct BandEirp: Hashable, Sendable {
        let frequencyMhz: Double
        let watts: Double
    }

    struct TiltScale: Sendable {
        let low: Double
        let high: Double
    }

    struct Comparison: Sendable {
        let added: Int
        let changed: Int
        let removed: [Removed]
        var hasChanges: Bool { added > 0 || changed > 0 || !removed.isEmpty }
    }

    struct Removed: Sendable {
        let manufacturer: String?
        let model: String?
        let direction: Azimuth?
        let heightMeters: Double
    }

    let groups: [Group]
    let antennaCount: Int
    let directionCount: Int
    let heights: [HeightLevel]
    let tiltScale: TiltScale
    let comparison: Comparison?

    static func title(of direction: Azimuth?) -> String {
        switch direction {
        case .omni?: String(localized: "emf-direction-omni", defaultValue: "Omnidirectional", comment: "A group of omnidirectional antennas in an EMF report")
        case let azimuth?: azimuth.title
        case nil: String(localized: "No direction", comment: "An antenna the EMF report gives no azimuth for")
        }
    }

    private static func direction(of antenna: EMFAntennaReport.Antenna) -> Azimuth? {
        antenna.azimuth.map { Azimuth($0) }
    }
}

extension AntennaTable {
    init(antennas: [EMFAntennaReport.Antenna], older: [EMFAntennaReport.Antenna]?) {
        let matches = older.map { Self.match(antennas, older: $0) }
        var added = 0
        var changed = 0
        var grouped: [Azimuth?: [GroupEntry]] = [:]
        for (index, antenna) in antennas.enumerated() {
            let previous = matches?.pairs[index]
            if let previous, Self.isChanged(antenna, previous: previous) { changed += 1 }
            let row = Row(
                id: index,
                model: antenna.model,
                manufacturer: antenna.manufacturer,
                heightMeters: antenna.heightMeters,
                totalEirpWatts: antenna.totalEirpWatts,
                previousEirpWatts: previous?.totalEirpWatts.flatMap { $0 == antenna.totalEirpWatts ? nil : $0 },
                isNew: older != nil && previous == nil,
                lines: Self.lines(antenna, previous: previous)
            )
            if row.isNew { added += 1 }
            grouped[Self.direction(of: antenna), default: []].append((antenna, row))
        }

        groups = Self.sortedGroups(grouped)
        antennaCount = antennas.count
        directionCount = groups.count(where: { $0.direction?.degrees != nil })
        heights = Dictionary(grouping: antennas, by: \.heightMeters)
            .map { HeightLevel(meters: $0.key, count: $0.value.count) }
            .sorted { $0.meters > $1.meters }

        let tilts = antennas.flatMap(\.bands).flatMap { band in
            [band.measuredTilt, band.tiltRange?.min, band.tiltRange?.max].compactMap { $0 }
        }
        tiltScale = TiltScale(low: min(0, tilts.min() ?? 0), high: max(1, tilts.max() ?? 1))

        if let matches, let older {
            comparison = Comparison(added: added, changed: changed, removed: Self.removed(from: older, usedOlder: matches.usedOlder))
        } else {
            comparison = nil
        }
    }

    private typealias GroupEntry = (antenna: EMFAntennaReport.Antenna, row: Row)

    private static func sortedGroups(_ grouped: [Azimuth?: [GroupEntry]]) -> [Group] {
        grouped.keys.sorted { lhs, rhs in
            switch (lhs, rhs) {
            case let (lhs?, rhs?): lhs < rhs
            case (_?, nil): true
            case (nil, _): false
            }
        }.map { direction in
            let entries = grouped[direction, default: []].sorted { lhs, rhs in
                if lhs.antenna.heightMeters != rhs.antenna.heightMeters { return lhs.antenna.heightMeters > rhs.antenna.heightMeters }
                switch (lhs.antenna.rowNumber, rhs.antenna.rowNumber) {
                case let (left?, right?) where left != right: return left < right
                case (_?, nil): return true
                case (nil, _?): return false
                default: return lhs.row.id < rhs.row.id
                }
            }
            let frequencies = Set(entries.flatMap { $0.antenna.bands.map(\.frequencyMhz) }).sorted()
            return Group(direction: direction, antennas: entries.map { $0.row }, frequencies: frequencies)
        }
    }

    private static func removed(from older: [EMFAntennaReport.Antenna], usedOlder: Set<Int>) -> [Removed] {
        older.indices.filter { !usedOlder.contains($0) }.map { index in
            let antenna = older[index]
            return Removed(manufacturer: antenna.manufacturer, model: antenna.model, direction: direction(of: antenna), heightMeters: antenna.heightMeters)
        }
    }

    private struct MatchKey: Hashable {
        let azimuth: Double?
        let height: Double
        let frequencies: [Double]

        init(_ antenna: EMFAntennaReport.Antenna) {
            azimuth = antenna.azimuth
            height = antenna.heightMeters
            frequencies = Set(antenna.bands.map(\.frequencyMhz)).sorted()
        }
    }

    private static func match(_ antennas: [EMFAntennaReport.Antenna], older: [EMFAntennaReport.Antenna]) -> (pairs: [Int: EMFAntennaReport.Antenna], usedOlder: Set<Int>) {
        var used = Set<Int>()
        var pairs: [Int: EMFAntennaReport.Antenna] = [:]
        let olderKeys = older.map(MatchKey.init)
        for (index, antenna) in antennas.enumerated() {
            let key = MatchKey(antenna)
            guard let match = olderKeys.indices.first(where: { !used.contains($0) && olderKeys[$0] == key }) else { continue }
            used.insert(match)
            pairs[index] = older[match]
        }
        return (pairs, used)
    }

    private static func isChanged(_ antenna: EMFAntennaReport.Antenna, previous: EMFAntennaReport.Antenna) -> Bool {
        if let before = previous.totalEirpWatts, before != antenna.totalEirpWatts { return true }
        return antenna.bands.contains { band in
            guard let before = previousBand(band, in: previous) else { return false }
            return before.measuredTilt != band.measuredTilt
        }
    }

    private static func previousBand(_ band: EMFAntennaReport.Band, in previous: EMFAntennaReport.Antenna) -> EMFAntennaReport.Band? {
        let sameFrequency = previous.bands.filter { $0.frequencyMhz == band.frequencyMhz }
        return sameFrequency.first { $0.rat == band.rat } ?? sameFrequency.first
    }

    private struct TiltKey: Hashable {
        let measured: Double?
        let range: EMFAntennaReport.TiltRange?
    }

    private static func lines(_ antenna: EMFAntennaReport.Antenna, previous: EMFAntennaReport.Antenna?) -> [BandLine] {
        let bands = antenna.bands.enumerated().sorted { lhs, rhs in
            lhs.element.frequencyMhz == rhs.element.frequencyMhz ? lhs.offset < rhs.offset : lhs.element.frequencyMhz < rhs.element.frequencyMhz
        }.map(\.element)
        var order: [TiltKey] = []
        var byTilt: [TiltKey: [EMFAntennaReport.Band]] = [:]
        for band in bands {
            let key = TiltKey(measured: band.measuredTilt, range: band.tiltRange)
            if byTilt[key] == nil { order.append(key) }
            byTilt[key, default: []].append(band)
        }
        return order.enumerated().map { index, key in
            let lineBands = byTilt[key] ?? []
            var previousTilts: [Double] = []
            if let previous {
                for band in lineBands {
                    if let tilt = previousBand(band, in: previous)?.measuredTilt, !previousTilts.contains(tilt) { previousTilts.append(tilt) }
                }
                if let current = key.measured, previousTilts == [current] { previousTilts = [] }
            }
            var eirps: [BandEirp] = []
            for band in lineBands {
                guard let watts = band.eirpWatts, watts != antenna.totalEirpWatts else { continue }
                let eirp = BandEirp(frequencyMhz: band.frequencyMhz, watts: watts)
                if !eirps.contains(eirp) { eirps.append(eirp) }
            }
            return BandLine(id: index, clusters: clusters(lineBands), measuredTilt: key.measured, tiltRange: key.range, previousTilts: previousTilts, bandEirps: eirps)
        }
    }

    private static func clusters(_ bands: [EMFAntennaReport.Band]) -> [RatCluster] {
        var result: [RatCluster] = []
        for band in bands {
            let generation = band.rat?.generation
            if let last = result.last, last.generation == generation {
                if !last.frequencies.contains(band.frequencyMhz) {
                    result[result.count - 1].frequencies.append(band.frequencyMhz)
                }
            } else {
                result.append(RatCluster(generation: generation, frequencies: [band.frequencyMhz]))
            }
        }
        return result
    }
}
