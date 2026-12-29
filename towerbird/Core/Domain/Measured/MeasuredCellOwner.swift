struct MeasuredCellOwner {
    let query: MeasuredCellsQuery
    let siteIDs: Set<Int>
    let cells: [MeasuredCell]
    let databaseCells: [Cell]

    init(_ station: Station, measured: [MeasuredCell]) {
        query = .stations([station.id])
        cells = measured.filter { $0.matchedStationId == station.id }
        siteIDs = Set(cells.compactMap(\.observedSiteId))
        databaseCells = station.cells ?? []
    }

    init(estimatedSites ids: some Sequence<Int>) {
        siteIDs = Set(ids)
        query = .sites(siteIDs)
        cells = []
        databaseCells = []
    }
}
