import Foundation

enum LinkFormat {
    static func speed(_ mbps: Double) -> String {
        Formatting.speed(mbps, gbpsFractionDigits: 2...2)
    }

    static func frequency(_ mhz: Double) -> String {
        if mhz < 1000 { return "\(number(mhz)) MHz" }
        let ghz = mhz / 1000
        return ghz == ghz.rounded() ? "\(Int(ghz)) GHz" : "\(ghz.formatted(.number.precision(.fractionLength(1)).grouping(.never))) GHz"
    }

    static func bandwidth(_ capacity: String) -> String {
        guard let value = Double(capacity) else { return capacity }
        return value >= 1000 ? speed(value) : "\(number(value)) Mbps"
    }

    static func number(_ value: Double) -> String {
        value == value.rounded() ? String(Int64(value)) : value.formatted(.number.grouping(.never))
    }
}
