import Foundation

extension Sightings {
    var summary: String? {
        guard let days else { return nil }
        guard let first = days.first else { return String(localized: "Measured on \(days.last)", comment: "A date") }
        return String(localized: "First measured \(first), last \(days.last)", comment: "Two dates, as in First measured 3 Mar, last 14 Dec 2026")
    }

    var dateRange: String? {
        guard let days else { return nil }
        return [days.first, days.last].compactMap { $0 }.joined(separator: " - ")
    }

    var shortLastDay: String? {
        lastDay.map { Calendar.current.isDate($0, equalTo: .now, toGranularity: .year) ? Formatting.dayMonth($0) : Formatting.shortDate($0) }
    }

    private var days: (first: String?, last: String)? {
        guard let firstDay, let lastDay else { return nil }
        let last = Formatting.shortDate(lastDay)
        guard firstSeenOn != lastSeenOn else { return (nil, last) }
        let isSameYear = firstSeenOn.prefix(4) == lastSeenOn.prefix(4)
        return (isSameYear ? Formatting.dayMonth(firstDay) : Formatting.shortDate(firstDay), last)
    }
}
