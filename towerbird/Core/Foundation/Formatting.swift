import CoreLocation
import Foundation

enum Formatting {
    static func distance(_ meters: CLLocationDistance, units: UnitSystem) -> String {
        let (small, large) = lengthUnits(units)
        let smallValue = (converted(meters, to: small) / 10).rounded() * 10
        if smallValue < 1000 {
            return length(smallValue, unit: small)
        }
        let largeValue = converted(meters, to: large)
        return (largeValue * 10).rounded() < 1000 ? length(largeValue, unit: large, fractionDigits: 1...1) : length(largeValue.rounded(), unit: large)
    }

    static func preciseDistance(_ meters: Double, units: UnitSystem) -> String {
        let (small, large) = lengthUnits(units)
        let smallValue = converted(meters, to: small).rounded()
        return smallValue >= 1000 ? length(converted(meters, to: large), unit: large, fractionDigits: 2...2) : length(smallValue, unit: small)
    }

    static func height(_ meters: Double, units: UnitSystem, fractionDigits: ClosedRange<Int> = 0...0) -> String {
        switch units {
        case .metric:
            return length(meters, unit: .meters, fractionDigits: fractionDigits)
        case .imperial:
            let feet = converted(meters, to: .feet).rounded()
            return length(feet == 0 ? 0 : feet, unit: .feet)
        }
    }

    static func lengthUnits(_ units: UnitSystem) -> (small: UnitLength, large: UnitLength) {
        units == .metric ? (.meters, .kilometers) : (.feet, .miles)
    }

    static func converted(_ meters: Double, to unit: UnitLength) -> Double {
        Measurement(value: meters, unit: UnitLength.meters).converted(to: unit).value
    }

    static func speed(_ mbps: Double, gbpsFractionDigits: ClosedRange<Int>) -> String {
        guard mbps >= 1000 else { return "\(Int(mbps.rounded())) Mbps" }
        return "\((mbps / 1000).formatted(.number.precision(.fractionLength(gbpsFractionDigits)).grouping(.never))) Gbps"
    }

    static func length(_ value: Double, unit: UnitLength, fractionDigits: ClosedRange<Int> = 0...0) -> String {
        Measurement(value: value, unit: unit).formatted(.measurement(
            width: .abbreviated,
            usage: .asProvided,
            numberFormatStyle: .number.precision(.fractionLength(fractionDigits)).grouping(.never)
        ))
    }

    static func relative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .named, unitsStyle: .wide))
    }

    static func shortRelative(_ date: Date) -> String {
        date.formatted(.relative(presentation: .numeric, unitsStyle: .abbreviated))
    }

    static func shortDate(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated).year())
    }

    static func dayMonth(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.abbreviated))
    }

    static func monthYear(_ date: Date, month: Date.FormatStyle.Symbol.Month = .abbreviated) -> String {
        date.formatted(.dateTime.month(month).year())
    }

    static func fullDateTime(_ date: Date) -> String {
        date.formatted(.dateTime.day().month(.wide).year().hour().minute())
    }

    static func coordinate(_ coordinate: CLLocationCoordinate2D, decimals: Int = 5) -> String {
        "\(fixed(coordinate.latitude, fractionDigits: decimals)), \(fixed(coordinate.longitude, fractionDigits: decimals))"
    }

    static func rawCoordinate(_ coordinate: CLLocationCoordinate2D) -> String {
        "\(plainNumber(coordinate.latitude)), \(plainNumber(coordinate.longitude))"
    }

    // "\(value)" switches to an exponent below 1e-4
    static func plainNumber(_ value: Double) -> String {
        Decimal(string: "\(value)", locale: Locale(identifier: "en_US_POSIX"))?.description ?? "\(value)"
    }

    static func dmsCoordinate(_ coordinate: CLLocationCoordinate2D) -> String {
        dms(coordinate.latitude, positive: "N", negative: "S") + " " + dms(coordinate.longitude, positive: "E", negative: "W")
    }

    private static func dms(_ value: Double, positive: String, negative: String) -> String {
        let absolute = abs(value)
        let degrees = absolute.rounded(.down)
        let minutesDecimal = (absolute - degrees) * 60
        let minutes = minutesDecimal.rounded(.down)
        let seconds = fixed((minutesDecimal - minutes) * 60, fractionDigits: 1)
        return "\(Int(degrees))°\(Int(minutes))'\(seconds)\"\(value >= 0 ? positive : negative)"
    }

    // String(format:) rounds exact halves to even, so they're nudged away from zero
    private static func fixed(_ value: Double, fractionDigits: Int) -> String {
        let isExactHalf = (abs(value) * Double(1 << (fractionDigits + 1))).truncatingRemainder(dividingBy: 2) == 1
        var nudged = value
        if isExactHalf { nudged = value < 0 ? value.nextDown : value.nextUp }
        return String(format: "%.\(fractionDigits)f", nudged)
    }
}
