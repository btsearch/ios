import Foundation

struct Band: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let rat: Rat
    let code: String?
    let number: Int?
    let name: String
    let labelMhz: Int?
    let duplex: String?
    let variant: String?

    var frequencyText: String {
        labelMhz.map { Self.frequencyLabel(mhz: $0) } ?? name
    }

    var numberText: String? {
        switch rat {
        case .lte: number.map { "B\($0)" }
        case .nr: number.map { "n\($0)" }
        default: nil
        }
    }

    var isEGsm: Bool { code == "E-GSM900" }

    var fullLabel: String {
        [frequencyText, numberText, isEGsm ? "(E)" : nil].compactMap { $0 }.joined(separator: " ")
    }

    static func frequencyLabel(mhz: Int) -> String {
        isGigahertz(mhz) ? (Double(mhz) / 1000).formatted(.number.precision(.fractionLength(0...1))) + " GHz" : String(mhz)
    }

    static func frequencyTitle(mhz: Int) -> String {
        isGigahertz(mhz) ? frequencyLabel(mhz: mhz) : "\(mhz) MHz"
    }

    static func isGigahertz(_ mhz: Int) -> Bool {
        mhz >= 6000
    }
}

struct BandPlanEntry: Decodable, Hashable, Sendable {
    let bandId: Int
}
