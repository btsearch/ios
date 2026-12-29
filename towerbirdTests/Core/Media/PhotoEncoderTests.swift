import Foundation
import ImageIO
import Testing
@testable import towerbird

struct PhotoEncoderTests {
    private let now = Date(timeIntervalSince1970: 1_714_557_600)

    private func takenAt(_ original: String?, offset: String? = nil, digitized: String? = nil) -> Date? {
        var exif: [CFString: Any] = [:]
        exif[kCGImagePropertyExifDateTimeOriginal] = original
        exif[kCGImagePropertyExifOffsetTimeOriginal] = offset
        exif[kCGImagePropertyExifDateTimeDigitized] = digitized
        return PhotoEncoder.takenAt(in: [kCGImagePropertyExifDictionary: exif], now: now)
    }

    private func utc(_ text: String) -> Date? {
        try? Date(text, strategy: .iso8601)
    }

    private func phoneTime(day: Int, hour: Int) -> Date? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        return calendar.date(from: DateComponents(year: 2024, month: 4, day: day, hour: hour))
    }

    @Test func theOffsetTagPlacesTheDateElseThePhonesZoneDoes() {
        #expect(takenAt("2024:04:30 12:00:00", offset: "+02:00") == utc("2024-04-30T10:00:00Z"))
        #expect(takenAt("2024:04:30 12:00:00", offset: "-03:30") == utc("2024-04-30T15:30:00Z"))
        #expect(takenAt("2024:04:30 12:00:00") == phoneTime(day: 30, hour: 12))
        #expect(takenAt("2024:04:30 12:00:00", offset: "  :  ") == phoneTime(day: 30, hour: 12))
    }

    @Test func anEmptyOriginalDateFallsBackToTheDigitizedOne() {
        #expect(takenAt("0000:00:00 00:00:00", digitized: "2024:04:30 12:00:00") == phoneTime(day: 30, hour: 12))
        #expect(takenAt("0000:00:00 00:00:00") == nil)
        #expect(takenAt(nil) == nil)
        #expect(PhotoEncoder.takenAt(in: [:], now: now) == nil)
    }

    @Test func aFastCameraClockGivesAMinuteBeforeNowAndADateFarAheadGivesNone() {
        #expect(takenAt("2024:05:01 12:00:00", offset: "+00:00") == now.addingTimeInterval(-60))
        #expect(takenAt("2024:05:03 12:00:00", offset: "+00:00") == nil)
        #expect(PhotoEncoder.latestTakenAt(now: now) == now.addingTimeInterval(-60))
    }
}
