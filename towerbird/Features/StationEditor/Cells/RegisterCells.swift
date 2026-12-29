import Foundation

@MainActor
enum RegisterCells {
    private static let deviceRegistry = "device-registry"
    // A permit doesn't say E-GSM, so GSM 900 is plain
    private static let plainGsm900 = "P-GSM900"
    private static let commercial = "commercial"

    private struct Group {
        let rat: Rat
        let mhz: Int
        let variant: String
        var permits: [Permit]
    }

    static func cells(for permits: [Permit], catalog: Catalog, countryCode: String?, conventions: EditConventions) -> [CellDraft] {
        var groups: [Group] = []
        for permit in permits {
            guard let label = permit.label, let rat = label.rat, Rat.known.contains(rat), let mhz = label.labelMhz else { continue }
            let variant = label.variant ?? commercial
            if let index = groups.firstIndex(where: { $0.rat == rat && $0.mhz == mhz && $0.variant == variant }) {
                groups[index].permits.append(permit)
            } else {
                groups.append(Group(rat: rat, mhz: mhz, variant: variant, permits: [permit]))
            }
        }
        let counts = groups.map { group in group.permits.first { $0.datasets?.contains(deviceRegistry) == true }?.sectors?.count }
        let fallback = counts.compactMap { $0 }.filter { $0 > 0 }.min() ?? 1
        let order = groups.indices.sorted { (groups[$0].rat.sortOrder, $0) < (groups[$1].rat.sortOrder, $1) }
        return order.flatMap { index -> [CellDraft] in
            let group = groups[index]
            let matches = catalog.bands(for: group.rat, countryCode: countryCode).filter { $0.labelMhz == group.mhz && ($0.variant ?? commercial) == group.variant }
            guard !matches.isEmpty else { return [] }
            let bandID = matches.count == 1 ? matches[0].id : matches.first { $0.code == plainGsm900 }?.id
            return (0..<max(counts[index] ?? fallback, 1)).map { number in
                CellDraft.new(group.rat, conventions: conventions, id: DraftKey.registerCell(group: index, number: number), bandID: bandID)
            }
        }
    }
}
