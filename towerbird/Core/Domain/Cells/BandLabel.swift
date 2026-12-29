import Foundation

struct BandLabel: Hashable, Sendable {
    struct Key: Hashable, Codable, Sendable {
        let rat: Rat
        let label: String
        let code: String?
    }

    let key: Key
    let mhz: Int?
    let number: Int?

    init(rat: Rat, band: Band?) {
        key = Key(rat: rat, label: band?.frequencyText ?? String(localized: "Unknown band"), code: band?.numberText)
        mhz = band?.labelMhz
        number = band?.number
    }

    var rat: Rat { key.rat }
    var label: String { key.label }
    var code: String? { key.code }
    var generation: String? { key.rat.generation }
    var name: String { [label, code].compactMap { $0 }.joined(separator: " ") }

    static func distinct(in cells: [Cell], lookup: (Int?) -> Band?) -> [BandLabel] {
        distinct(in: cells.map { (rat: $0.rat, band: $0.band ?? lookup($0.bandId)) })
    }

    static func distinct(in cells: [(rat: Rat, band: Band?)]) -> [BandLabel] {
        cells.map { BandLabel(rat: $0.rat, band: $0.band) }
            .uniqued(by: \.key)
            .sorted { $0.order < $1.order }
    }

    var order: (Int, Int, Int, String, String) {
        (rat.sortOrder, mhz ?? .max, number ?? .max, label, code ?? "")
    }
}
