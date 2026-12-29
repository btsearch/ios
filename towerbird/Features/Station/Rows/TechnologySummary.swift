import SwiftUI

extension Catalog {
    func technologySummary(of station: Station, nameFont: Font) -> AttributedString? {
        Self.technologySummary(of: (station.cells ?? []).map { (rat: $0.rat, mhz: ($0.band ?? band($0.bandId))?.labelMhz) }, nameFont: nameFont)
    }

    func technologySummary(of permits: [Permit], nameFont: Font) -> AttributedString? {
        Self.technologySummary(of: permits.compactMap { permit in permit.label?.rat.map { (rat: $0, mhz: permit.label?.labelMhz) } }, nameFont: nameFont)
    }

    static func technologySummary(of bands: [(rat: Rat, mhz: Int?)], nameFont: Font) -> AttributedString? {
        let byRat = Dictionary(grouping: bands.filter { $0.rat != .other }, by: \.rat)
        guard !byRat.isEmpty else { return nil }
        var summary = AttributedString()
        for rat in byRat.keys.sorted(by: { $0.sortOrder < $1.sortOrder }) {
            let labels = Set(byRat[rat, default: []].compactMap(\.mhz)).sorted()
            var name = AttributedString(rat.name)
            name.font = nameFont
            if !summary.characters.isEmpty { summary += AttributedString(" / ") }
            summary += name
            if !labels.isEmpty { summary += AttributedString(" " + labels.map { Band.frequencyLabel(mhz: $0) }.joined(separator: " ")) }
        }
        return summary
    }
}
