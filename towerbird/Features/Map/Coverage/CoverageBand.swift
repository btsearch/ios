struct CoverageBand: Identifiable {
    private static let sameDirectionDegrees = 30.0

    let label: BandLabel
    let cells: [CoverageCell]

    var id: BandLabel.Key { label.key }
    var readings: Int { cells.reduce(0) { $0 + $1.measured.sampleCount } }

    var name: String { label.name }

    func cell(facing other: CoverageCell) -> CoverageCell? {
        guard let direction = other.direction else { return nil }
        return cells
            .filter { $0.colorIndex == other.colorIndex }
            .compactMap { cell in cell.direction.map { (cell: cell, turn: Azimuth.turn(from: $0, to: direction)) } }
            .filter { $0.turn <= Self.sameDirectionDegrees }
            .min { ($0.turn, -$0.cell.measured.sampleCount) < ($1.turn, -$1.cell.measured.sampleCount) }?
            .cell
    }
}

extension CoverageBand {
    @MainActor
    static func bands(of cells: [MeasuredCell], station: CoverageStation, catalog: Catalog) -> [CoverageBand] {
        let colors = CoverageDirections.colorIndexes(of: cells, station: station.record)
        let directions = station.isEstimated ? cells.measuredDirections().cellDirections() : [:]
        return cells
            .groupedInOrder { BandLabel(rat: $0.rat, band: catalog.band($0.bandId)).key }
            .map { _, measured in
                let shown = measured.map { cell in
                    CoverageCell(
                        measured: cell,
                        azimuth: station.record?.azimuth(of: cell),
                        colorIndex: colors[cell.id],
                        isMissingFromDatabase: !station.isEstimated && cell.matchedCellId == nil,
                        measuredDirection: directions[cell.id]
                    )
                }
                return CoverageBand(label: BandLabel(rat: measured[0].rat, band: catalog.band(measured[0].bandId)), cells: shown.sorted { $0.order < $1.order })
            }
            .sorted { $0.label.order < $1.label.order }
    }
}

private extension CoverageCell {
    var order: (Int, Double, Int, Int) {
        (azimuth?.degrees == nil ? 1 : 0, direction ?? 360, measured.number ?? .max, id)
    }
}
