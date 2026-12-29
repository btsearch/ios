import Foundation
import Testing
@testable import towerbird

@MainActor
struct TrailsPaintTests {
    @Test
    func levelsStepPerTechnologyAndUnknownOnesReadAsUMTS() throws {
        let paint = TrailsPaint.levelColor(isDark: false)
        #expect(paint.first as? String == "match")
        #expect(try Self.json(paint[1] as? [Any] ?? []) == #"["get","rat"]"#)
        let umts = try #require(paint.firstIndex { $0 as? String == Rat.umts.rawValue })
        let umtsSteps = try Self.json(try #require(paint[umts + 1] as? [Any]))
        #expect(try Self.json(try #require(paint.last as? [Any])) == umtsSteps)
        #expect(umtsSteps.hasPrefix(#"["step",["get","level"]"#))
    }

    @Test
    func technologiesAndBandsFilterTheSquares() throws {
        guard case .everything = TrailsPaint.filter(rats: [], bands: nil) else { throw Unexpected() }
        guard case .nothing = TrailsPaint.filter(rats: [.lte], bands: TrailBands(bandIDs: [], includesUnknown: false)) else { throw Unexpected() }
        guard case let .only(rats) = TrailsPaint.filter(rats: [.lte], bands: nil) else { throw Unexpected() }
        #expect(rats == NSPredicate(format: "%K IN %@", "rat", ["lte"] as NSArray))
        guard case let .only(both) = TrailsPaint.filter(rats: [.nr, .lte], bands: TrailBands(bandIDs: [3, 7], includesUnknown: true)) else { throw Unexpected() }
        #expect(both.predicateFormat == #"rat IN {"nr", "lte"} AND (bandId IN {3, 7} OR bandId == nil)"#)
    }

    @Test
    func ownTrailsGetFullerWithMoreReadings() throws {
        for isDark in [false, true] {
            let paint = TrailsPaint.readingsColor(isDark: isDark)
            #expect(paint.first as? String == "step")
            #expect(try Self.json(paint[1] as? [Any] ?? []) == #"["get","samples"]"#)
            let alphas = stride(from: 2, to: paint.count, by: 2).compactMap { Self.rgba(paint[$0]).last }
            #expect(alphas.count > 1)
            #expect(alphas == alphas.sorted() && Set(alphas).count == alphas.count)
        }
    }

    @Test
    func cutValuesSitOnTheBordersBetweenSwatches() {
        #expect([1, 2, 3, 4].map { TrailScale.border($0, width: 168) } == [33, 67, 101, 135])
    }

    private struct Unexpected: Error {}

    private static func rgba(_ value: Any) -> [Double] {
        guard let parts = value as? [Any], parts.first as? String == "rgba" else { return [] }
        return parts.dropFirst().compactMap { ($0 as? Int).map(Double.init) ?? $0 as? Double }
    }

    private static func json(_ value: [Any]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: value, options: [.withoutEscapingSlashes]), as: UTF8.self)
    }
}
