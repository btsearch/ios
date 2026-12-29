import CoreLocation

enum MeasuredCellSubject: Hashable {
    case database(Station, Cell)
    case estimated(EstimatedStation, MeasuredCell, CellDirection?)

    var query: MeasuredCellsQuery {
        switch self {
        case let .database(station, _): .stations([station.id])
        case let .estimated(station, _, _): .sites(station.siteIDs)
        }
    }

    func owner(measured cells: [MeasuredCell]) -> MeasuredCellOwner {
        switch self {
        case let .database(station, _): MeasuredCellOwner(station, measured: cells)
        case let .estimated(station, _, _): MeasuredCellOwner(estimatedSites: station.siteIDs)
        }
    }

    var databaseCell: Cell? {
        guard case let .database(_, cell) = self else { return nil }
        return cell
    }

    var azimuth: Azimuth? {
        guard case let .database(station, cell) = self else { return nil }
        return station.azimuth(of: cell)
    }

    var coordinate: CLLocationCoordinate2D? {
        switch self {
        case let .database(station, _): station.location?.coordinate
        case let .estimated(station, _, _): station.named.coordinate
        }
    }

    func measured(in cells: [MeasuredCell]?) -> MeasuredCell? {
        switch self {
        case let .database(_, cell): cells?.busiest(ofDatabaseCell: cell.id)
        case let .estimated(_, cell, _): cells?.first { $0.id == cell.id } ?? cell
        }
    }

    func isMeasured(by cell: MeasuredCell) -> Bool {
        switch self {
        case let .database(_, own): cell.matchedCellId == own.id
        case let .estimated(_, own, _): cell.id == own.id
        }
    }

    func coverage(cellID: Int) -> MapRequest {
        switch self {
        case let .database(station, _): .coverage(station, cellID: cellID)
        case let .estimated(station, _, _): .estimatedCoverage(station, cellID: cellID)
        }
    }
}
