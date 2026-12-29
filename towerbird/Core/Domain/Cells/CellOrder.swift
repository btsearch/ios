import Foundation

struct CellOrderKey: Comparable {
    private let ranks: [Int]

    init(rat: Rat, mode: NRMode?, mhz: Int?, azimuth: Int?, value: (CellField) -> Int?, tiebreak: Int) {
        let schema = CellSchema(rat: rat, mode: mode)
        let node = schema.nodeField.flatMap(value) ?? 0
        let cell = value(schema.cellIDField) ?? 0
        let isNonStandalone = schema.isNonStandalone
        ranks = [rat.sortOrder, isNonStandalone ? 1 : 0, mhz ?? 0, isNonStandalone ? azimuth ?? Int.max : 0, node, cell, tiebreak]
    }

    static func < (lhs: CellOrderKey, rhs: CellOrderKey) -> Bool {
        lhs.ranks.lexicographicallyPrecedes(rhs.ranks)
    }
}

extension Cell {
    func orderKey(azimuths: [Int: Int?]) -> CellOrderKey {
        let azimuth: Int? = sectorId.flatMap { azimuths[$0] ?? nil }
        return CellOrderKey(rat: rat, mode: mode, mhz: band?.labelMhz, azimuth: azimuth, value: { value(for: $0) }, tiebreak: id)
    }
}
