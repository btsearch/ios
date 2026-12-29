import Foundation

enum APIDate {
    private static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    private static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static let calendarDay: DateFormatter = {
        let formatter = DateFormatter()
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .autoupdatingCurrent
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()

    static func parse(_ string: String) -> Date? {
        parseInternetDateTime(string) ?? fractional.date(from: string) ?? plain.date(from: string)
    }

    // ISO8601DateFormatter is too slow for a page of microwave links
    private static func parseInternetDateTime(_ string: String) -> Date? {
        let bytes = Array(string.utf8)
        let zero = UInt8(ascii: "0")
        let digits = zero...UInt8(ascii: "9")
        func number(_ start: Int, _ count: Int) -> Int? {
            guard start + count <= bytes.count else { return nil }
            var value = 0
            for byte in bytes[start..<start + count] {
                guard digits.contains(byte) else { return nil }
                value = value * 10 + Int(byte - zero)
            }
            return value
        }
        func zoneOffset(at start: Int) -> (seconds: Int, end: Int)? {
            switch bytes[start] {
            case UInt8(ascii: "Z"):
                return (0, start + 1)
            case UInt8(ascii: "+"), UInt8(ascii: "-"):
                let sign = bytes[start] == UInt8(ascii: "-") ? -1 : 1
                guard let hours = number(start + 1, 2) else { return nil }
                var next = start + 3
                if next < bytes.count, bytes[next] == UInt8(ascii: ":") { next += 1 }
                guard let minutes = number(next, 2) else { return nil }
                return (sign * (hours * 3600 + minutes * 60), next + 2)
            default:
                return nil
            }
        }
        guard bytes.count >= 20,
              bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-"), bytes[10] == UInt8(ascii: "T"),
              bytes[13] == UInt8(ascii: ":"), bytes[16] == UInt8(ascii: ":"),
              let year = number(0, 4), let month = number(5, 2), let day = number(8, 2),
              let hour = number(11, 2), let minute = number(14, 2), let second = number(17, 2),
              (1...12).contains(month), (1...31).contains(day), hour < 24, minute < 60, second < 60
        else { return nil }
        var index = 19
        var fraction = 0.0
        if bytes[index] == UInt8(ascii: ".") {
            index += 1
            let start = index
            var scale = 0.1
            while index < bytes.count, digits.contains(bytes[index]) {
                fraction += Double(bytes[index] - zero) * scale
                scale /= 10
                index += 1
            }
            guard index > start else { return nil }
        }
        guard index < bytes.count, let offset = zoneOffset(at: index), offset.end == bytes.count else { return nil }
        let seconds = daysSince1970(year: year, month: month, day: day) * 86400 + hour * 3600 + minute * 60 + second - offset.seconds
        return Date(timeIntervalSince1970: Double(seconds) + fraction)
    }

    private static func daysSince1970(year: Int, month: Int, day: Int) -> Int {
        let shiftedYear = month <= 2 ? year - 1 : year
        let era = (shiftedYear >= 0 ? shiftedYear : shiftedYear - 399) / 400
        let yearOfEra = shiftedYear - era * 400
        let dayOfYear = (153 * ((month + 9) % 12) + 2) / 5 + day - 1
        let dayOfEra = yearOfEra * 365 + yearOfEra / 4 - yearOfEra / 100 + dayOfYear
        return era * 146_097 + dayOfEra - 719_468
    }

    static func string(_ date: Date) -> String {
        fractional.string(from: date)
    }

    static func day(_ string: String?) -> Date? {
        guard let string else { return nil }
        return calendarDay.date(from: String(string.prefix(10)))
    }

    // DateFormatter is too slow for a page of microwave links, so this compares text
    static func isDay(_ string: String?, before day: String) -> Bool {
        guard let start = string?.prefix(10), parseInternetDateTime("\(start)T00:00:00Z") != nil else { return false }
        return start < day
    }

    static func dayString(_ date: Date) -> String {
        calendarDay.string(from: date)
    }

    static func dayHasPassed(_ string: String?) -> Bool {
        isDay(string, before: dayString(.now))
    }
}
