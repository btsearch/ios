import CoreLocation

struct CoverageStation: Identifiable, Positioned {
    let id: Int
    let place: CoveragePlace
    let latitude: Double
    let longitude: Double
    let operatorName: String?
    let brand: OperatorBrand
    let displayID: String
    let sightings: Sightings?
    let record: Station?
    let sites: [EstimatedSite]

    var title: String { [operatorName, displayID].compactMap { $0 }.joined(separator: " ") }

    var isEstimated: Bool { record == nil }

    func isAt(_ place: CoveragePlace) -> Bool {
        guard let siteID = place.siteID else { return place == self.place }
        return sites.contains { $0.id == siteID }
    }

    func owner(measured cells: [MeasuredCell]) -> MeasuredCellOwner {
        record.map { MeasuredCellOwner($0, measured: cells) } ?? MeasuredCellOwner(estimatedSites: sites.map(\.id))
    }

    func owns(_ cell: MeasuredCell) -> Bool {
        guard let record else { return sites.contains { site in site.cells.contains { $0.id == cell.id } } }
        return cell.matchedStationId == record.id
    }
}

@MainActor
extension CoverageStation {
    init(_ station: Station, at location: Location, catalog: Catalog) {
        self.init(
            id: station.id,
            place: .station(id: station.id, locationID: location.id),
            latitude: location.latitude,
            longitude: location.longitude,
            operatorName: catalog.operatorInfo(for: station)?.name,
            brand: catalog.brand(forOperatorID: station.operatorId),
            displayID: station.displayID,
            sightings: station.sightings,
            record: station,
            sites: []
        )
    }

    init(_ station: EstimatedStation, catalog: Catalog) {
        self.init(
            id: station.id,
            place: CoveragePlace(station),
            latitude: station.named.latitude,
            longitude: station.named.longitude,
            operatorName: catalog.operatorInfo(station.operatorID)?.name,
            brand: catalog.brand(forOperatorID: station.operatorID),
            displayID: station.title,
            sightings: station.sightings,
            record: nil,
            sites: station.sites
        )
    }

    static func stations(at location: Location, catalog: Catalog) -> [CoverageStation] {
        catalog.sortedForLocation(location.stations ?? []).map { CoverageStation($0, at: location, catalog: catalog) }
    }
}
