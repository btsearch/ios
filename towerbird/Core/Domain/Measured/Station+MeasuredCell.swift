extension Station {
    func databaseCell(of measured: MeasuredCell) -> Cell? {
        guard let id = measured.matchedCellId else { return nil }
        return cells?.first { $0.id == id }
    }

    func azimuth(of measured: MeasuredCell) -> Azimuth? {
        databaseCell(of: measured).flatMap(azimuth(of:))
    }

    func azimuth(of cell: Cell) -> Azimuth? {
        guard let sectorID = cell.sectorId else { return nil }
        return sectors?.first { $0.id == sectorID }.map { Azimuth($0.azimuth) }
    }
}
