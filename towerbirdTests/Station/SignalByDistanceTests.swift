import Foundation
import Testing
@testable import towerbird

struct SignalByDistanceTests {
    private static func levels(_ rings: [(from: Int, to: Int, sinr: Double?)]) throws -> [MeasuredCell.Geometry.Level] {
        let json = rings.map { #"{"fromMeters":\#($0.from),"toMeters":\#($0.to),"meanDbm":-90,"meanSinrDb":\#($0.sinr.map { "\($0)" } ?? "null")}"# }
        return try decoded([MeasuredCell.Geometry.Level].self, "[\(json.joined(separator: ","))]")
    }

    private static func localized(_ english: String) -> String {
        english.replacingOccurrences(of: ".", with: Locale.current.decimalSeparator ?? ".")
    }

    @Test
    func aFingerOverAGapPicksTheCloserRing() throws {
        let signal = try #require(SignalByDistance(Self.levels([(0, 250, nil), (1000, 1250, nil)]), metric: .level, rat: .lte))
        #expect(signal.ring(nearest: 100).fromMeters == 0)
        #expect(signal.ring(nearest: 500).fromMeters == 0)
        #expect(signal.ring(nearest: 800).fromMeters == 1000)
        #expect(signal.ring(nearest: 9000).fromMeters == 1000)
    }

    @Test
    func ringsWithoutSinrLeaveAGapAndNoSinrAtAllLeavesNoChart() throws {
        let some = try #require(SignalByDistance(Self.levels([(0, 250, 12), (250, 500, nil), (500, 750, 4)]), metric: .sinr, rat: .lte))
        #expect(some.rings.map(\.fromMeters) == [0, 500])
        #expect(some.maxMeters == 750)
        #expect(try SignalByDistance(Self.levels([(0, 250, nil)]), metric: .sinr, rat: .lte) == nil)
    }

    @Test
    func theSpokenSummarySaysWhereTheFirstMeasurementWasMade() throws {
        let far = try #require(SignalByDistance(Self.levels([(500, 750, nil), (1000, 1250, nil)]), metric: .level, rat: .lte))
        #expect(far.summary(units: .metric).contains("500-750 m"))
        let single = try #require(SignalByDistance(Self.levels([(0, 250, nil)]), metric: .level, rat: .lte))
        #expect(single.summary(units: .metric) == "\(CoverageMetric.level.text(-90)), 0-250 m")
    }

    @Test(arguments: [
        (0, 250, UnitSystem.metric, "0-250 m"),
        (750, 1000, UnitSystem.metric, "0.75-1 km"),
        (1000, 1250, UnitSystem.metric, "1-1.25 km"),
        (0, 250, UnitSystem.imperial, "0-820 ft"),
        (250, 500, UnitSystem.imperial, "0.16-0.31 mi"),
    ])
    func aRingNamesBothEndsInOneUnit(from: Int, to: Int, units: UnitSystem, expected: String) {
        #expect(SignalByDistance.Ring(fromMeters: from, toMeters: to, value: -90).title(units: units) == Self.localized(expected))
    }

    @Test(arguments: [250, 750, 3000, 14_750, 60_000], [UnitSystem.metric, .imperial])
    func theDistanceAxisStaysReadableAtAnyReach(reach: Int, units: UnitSystem) throws {
        let signal = try #require(SignalByDistance(Self.levels([(0, reach, nil)]), metric: .level, rat: .lte))
        let ticks = signal.ticks(units: units)
        let end = Formatting.converted(Double(reach), to: Formatting.lengthUnits(units).large)
        #expect((2...5).contains(ticks.count))
        #expect(ticks.allSatisfy { $0 <= end * 1.01 })
    }
}
