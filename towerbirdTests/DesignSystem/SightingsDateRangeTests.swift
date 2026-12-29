import Foundation
import Testing
@testable import towerbird

struct SightingsDateRangeTests {
    private static func range(_ first: String, _ last: String) -> String? {
        Sightings(firstSeenOn: first, lastSeenOn: last).dateRange
    }

    @Test
    func theRangeRepeatsNeitherTheDayNorTheYear() throws {
        let march2025 = try #require(APIDate.day("2025-03-03"))
        let march = try #require(APIDate.day("2026-03-03"))
        let december = try #require(APIDate.day("2026-12-14"))
        let end = Formatting.shortDate(december)

        #expect(Self.range("2026-12-14", "2026-12-14") == end)
        #expect(Self.range("2026-03-03", "2026-12-14") == "\(Formatting.dayMonth(march)) - \(end)")
        #expect(Self.range("2025-03-03", "2026-12-14") == "\(Formatting.shortDate(march2025)) - \(end)")
    }
}
