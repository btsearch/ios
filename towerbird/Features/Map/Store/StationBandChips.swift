enum StationBandChips {
    static func chips(for station: Station, lookup: (Int?) -> Band?) -> [BandLabel] {
        let sectorIDs = Set((station.sectors ?? []).map(\.id))
        let cells = (station.cells ?? []).filter { $0.sectorId.map(sectorIDs.contains) ?? false }
        return BandLabel.distinct(in: cells, lookup: lookup)
    }

    static func sectors(of station: Station, matching band: BandLabel.Key?, lookup: (Int?) -> Band?) -> [Sector] {
        let sectors = station.sectors ?? []
        guard let band else { return sectors }
        let matched = Set((station.cells ?? []).compactMap { cell in
            BandLabel(rat: cell.rat, band: cell.band ?? lookup(cell.bandId)).key == band ? cell.sectorId : nil
        })
        return sectors.filter { matched.contains($0.id) }
    }
}
