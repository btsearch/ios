import Foundation

enum EMFFormat {
    static func number(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    static func degrees(_ value: Double) -> String { "\(number(value))°" }

    static func watts(_ value: Double) -> String { "\(number(value)) W" }

    // Frequencies are labels, so "1800" and never "1 800"
    static func frequency(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }

    static func list(_ items: [String]) -> String {
        items.formatted(.list(type: .and))
    }
}
