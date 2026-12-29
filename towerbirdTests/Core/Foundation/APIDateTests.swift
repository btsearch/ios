import Foundation
import Testing
@testable import towerbird

struct APIDateTests {
    private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static func formatterDate(_ string: String) -> Date? {
        fractional.date(from: string) ?? plain.date(from: string)
    }

    fileprivate static func utc(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 0, _ minute: Int = 0, _ second: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute, second: second))!
    }

    @Test(arguments: [
        "2026-01-02T03:04:05Z",
        "2026-01-02T03:04:05+00:00",
        "2026-01-02T03:04:05+02:00",
        "2026-01-02T03:04:05-07:30",
        "2026-01-02T03:04:05+05:45",
        "2026-01-02T03:04:05+14:00",
        "2026-01-02T03:04:05-12:00",
        "2026-01-02T00:30:00+01:00",
        "2026-01-02T23:59:59-01:00",
        "2024-02-29T12:00:00Z",
        "2000-02-29T00:00:00Z",
        "2026-02-28T23:59:59Z",
        "2026-03-01T00:00:00Z",
        "2026-12-31T23:59:59Z",
        "2027-01-01T00:00:00Z",
        "1970-01-01T00:00:00Z",
        "1969-12-31T23:59:59Z",
        "1900-03-01T00:00:00Z",
        "1600-02-29T12:00:00Z",
        "2099-12-31T23:59:59Z",
        "2400-02-29T06:00:00Z",
        "9999-12-31T23:59:59Z",
    ])
    func wholeSecondsMatchTheFormatter(_ string: String) throws {
        let expected = try #require(Self.formatterDate(string))
        #expect(APIDate.parse(string) == expected)
    }

    @Test(arguments: [
        "2026-01-02T03:04:05.6Z",
        "2026-01-02T03:04:05.678Z",
        "2026-01-02T03:04:05.678901Z",
        "2026-01-02T03:04:05.678901234Z",
        "2026-01-02T03:04:05.000Z",
        "2026-01-02T03:04:05.999Z",
        "2026-01-02T03:04:05.5+02:00",
        "2026-01-02T03:04:05.250-03:30",
        "1969-12-31T23:59:59.500Z",
    ])
    func fractionsMatchTheFormatterToTheMillisecond(_ string: String) throws {
        let expected = try #require(Self.fractional.date(from: string))
        let parsed = try #require(APIDate.parse(string))
        #expect(abs(parsed.timeIntervalSince(expected)) < 0.001)
    }

    @Test(arguments: [
        ("2026-01-02T03:04:05.6Z", 0.6),
        ("2026-01-02T03:04:05.678Z", 0.678),
        ("2026-01-02T03:04:05.678901Z", 0.678901),
        ("2026-01-02T03:04:05.678901234Z", 0.678901234),
    ])
    func fractionsKeepTheirDigits(_ string: String, _ fraction: Double) throws {
        let parsed = try #require(APIDate.parse(string))
        let whole = Self.utc(2026, 1, 2, 3, 4, 5).timeIntervalSince1970
        #expect(abs(parsed.timeIntervalSince1970 - whole - fraction) < 1e-6)
    }

    @Test(arguments: [
        ("2026-01-02T03:04:05Z", APIDateTests.utc(2026, 1, 2, 3, 4, 5)),
        ("2026-01-02T03:04:05+02:00", APIDateTests.utc(2026, 1, 2, 1, 4, 5)),
        ("2026-01-02T03:04:05-07:30", APIDateTests.utc(2026, 1, 2, 10, 34, 5)),
        ("2026-01-01T00:30:00+01:00", APIDateTests.utc(2025, 12, 31, 23, 30, 0)),
        ("2024-02-29T23:00:00-02:00", APIDateTests.utc(2024, 3, 1, 1, 0, 0)),
        ("1969-07-20T20:17:40Z", APIDateTests.utc(1969, 7, 20, 20, 17, 40)),
        ("2262-04-11T23:47:16Z", APIDateTests.utc(2262, 4, 11, 23, 47, 16)),
    ])
    func parsesToTheInstantWritten(_ string: String, _ expected: Date) {
        #expect(APIDate.parse(string) == expected)
    }

    @Test(arguments: ["2026-01-02T03:04:05+0200", "2026-01-02T03:04:05-0730", "2026-01-02T03:04:05.250+0100"])
    func offsetsWithoutAColonMatchTheFormatter(_ string: String) {
        let parsed = APIDate.parse(string)
        let expected = Self.formatterDate(string)
        #expect(parsed?.timeIntervalSince1970.rounded() == expected?.timeIntervalSince1970.rounded())
    }

    @Test(arguments: [
        "",
        "2026",
        "2026-01-02",
        "2026-01-02T03:04",
        "2026-01-02T03:04:05",
        "2026-01-02T03:04:05.",
        "2026-01-02T03:04:05.Z",
        "2026-13-02T03:04:05Z",
        "2026-00-02T03:04:05Z",
        "2026-01-00T03:04:05Z",
        "2026-01-32T03:04:05Z",
        "2026-01-02T03:60:05Z",
        "2026-01-02T03:04:61Z",
        "2026-01-02 03:04:05Z",
        "2026-01-02T03:04:05X",
        "2026-01-02T03:04:05.12a4Z",
        "+2026-01-02T03:04:05Z",
        "not a date at all, but long enough",
    ])
    func invalidInputIsRejected(_ string: String) {
        #expect(APIDate.parse(string) == nil)
    }

    @Test(arguments: ["2026-01-02t03:04:05Z", "2026-01-02T03:04:05z", "2026-01-02t03:04:05.678z"])
    func lowercaseSeparatorsMatchTheFormatter(_ string: String) {
        #expect(APIDate.parse(string) == Self.formatterDate(string))
    }

    @Test(arguments: [
        "2026-02-29T00:00:00Z",
        "2026-02-30T00:00:00Z",
        "2026-02-31T00:00:00Z",
        "2026-04-31T00:00:00Z",
        "1900-02-29T00:00:00Z",
    ])
    func daysPastTheEndOfTheMonthMatchTheFormatter(_ string: String) {
        #expect(APIDate.parse(string) == Self.formatterDate(string))
    }

    @Test(arguments: [
        "2026-01-02T03:04:05+02",
        "2026-01-02T03:04:05+02:0",
        "2026-01-02T03:04:05Zjunk",
        "2026-01-02T03:04:05Z ",
        " 2026-01-02T03:04:05Z",
        "2026-01-02T03:04:05+02:00junk",
        "2026-01-02T24:04:05Z",
        "2026-1-02T03:04:05Z",
        "2026/01/02T03:04:05Z",
    ])
    func inputOnlyTheFormatterToleratesIsReadAsTheFormatterReadsIt(_ string: String) {
        #expect(APIDate.parse(string) == Self.formatterDate(string))
    }

    @Test
    func aLeapSecondMatchesTheFormatter() {
        let string = "2016-12-31T23:59:60Z"
        #expect(APIDate.parse(string) == Self.formatterDate(string))
    }

    @Test
    func stringWritesMillisecondsInUTC() throws {
        let date = Self.utc(2026, 11, 1, 23, 0, 0)
        #expect(APIDate.string(date) == "2026-11-01T23:00:00.000Z")
        let string = "2026-01-02T03:04:05.678Z"
        #expect(APIDate.string(try #require(APIDate.parse(string))) == string)
    }

    @Test
    func dayIsLocalMidnightOfTheWrittenDay() throws {
        let day = try #require(APIDate.day("2025-03-12"))
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute, .second], from: day)
        #expect(parts.year == 2025 && parts.month == 3 && parts.day == 12)
        #expect(parts.hour == 0 && parts.minute == 0 && parts.second == 0)
        #expect(APIDate.dayString(day) == "2025-03-12")
    }

    @Test
    func dayReadsOnlyTheLeadingDate() {
        #expect(APIDate.day("2025-03-12T23:30:00-05:00") == APIDate.day("2025-03-12"))
        #expect(APIDate.day("2024-02-29") != nil)
    }

    @Test(arguments: [nil, "", "12-03-2025", "yesterday"] as [String?])
    func dayOfNothingOrGarbageIsNil(_ string: String?) {
        #expect(APIDate.day(string) == nil)
    }

    @Test(arguments: [
        ("2026-05-09", true),
        ("2025-12-31", true),
        ("2026-05-09T23:59:59Z", true),
        ("2026-05-10", false),
        ("2026-05-11", false),
        ("2026-13-01", false),
        ("09-05-2026", false),
        ("", false),
        (nil, false),
    ] as [(String?, Bool)])
    func onlyAValidEarlierDayCountsAsBefore(_ string: String?, _ isBefore: Bool) {
        #expect(APIDate.isDay(string, before: "2026-05-10") == isBefore)
    }

    @Test
    func onlyADayBeforeTodayHasPassed() throws {
        let calendar = Calendar.current
        let yesterday = try #require(calendar.date(byAdding: .day, value: -1, to: .now))
        let tomorrow = try #require(calendar.date(byAdding: .day, value: 1, to: .now))
        #expect(APIDate.dayHasPassed(APIDate.dayString(yesterday)))
        #expect(APIDate.dayHasPassed("2000-01-01"))
        #expect(!APIDate.dayHasPassed(APIDate.dayString(.now)))
        #expect(!APIDate.dayHasPassed(APIDate.dayString(tomorrow)))
        #expect(!APIDate.dayHasPassed(nil))
        #expect(!APIDate.dayHasPassed("never"))
    }

    @Test
    func theAPIDecoderUsesTheParser() throws {
        struct Stamp: Decodable { let at: Date }
        let stamp = try JSONDecoder.api.decode(Stamp.self, from: Data(#"{"at":"2026-01-02T03:04:05+02:00"}"#.utf8))
        #expect(stamp.at == Self.utc(2026, 1, 2, 1, 4, 5))
        #expect(throws: DecodingError.self) {
            try JSONDecoder.api.decode(Stamp.self, from: Data(#"{"at":"2026-01-02"}"#.utf8))
        }
    }
}
