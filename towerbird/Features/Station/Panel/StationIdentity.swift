import SwiftUI

struct StationIdentity {
    let brand: OperatorBrand
    let operatorName: String
    var networkCode: String?
    let displayID: String?
    var note: PlaceTitleNote?
    var isConfirmed = false
    var networks: [SharedNetwork] = []
    let city: String?
    let status: StatusLabel?
    let address: String?
    var structure = StructureSummary(nil)
    var ownerBrand: OperatorBrand?
    let showsAddressPlaceholder: Bool
    let createdAt: Date?
    let updatedAt: Date?
}

extension StationIdentity {
    @MainActor
    init(_ station: Station, catalog: Catalog) {
        let location = station.location
        self.init(
            brand: catalog.brand(forOperatorID: station.operatorId),
            operatorName: catalog.operatorName(for: station),
            networkCode: catalog.networkCode(of: station),
            displayID: station.displayID,
            isConfirmed: station.isConfirmed,
            networks: StationNetworks(catalog: catalog, station: station).networks(of: station),
            city: location?.city?.nonBlankValue,
            status: StatusLabel(station),
            address: location?.address?.nonBlankValue,
            structure: StructureSummary(location?.structure),
            ownerBrand: location?.structure?.owner.flatMap { catalog.ownerBrand($0) },
            showsAddressPlaceholder: true,
            createdAt: station.createdAt,
            updatedAt: station.updatedAt
        )
    }

    @MainActor
    init(_ site: OfficialSite, catalog: Catalog) {
        self.init(
            brand: catalog.brand(forOperatorID: site.operatorId),
            operatorName: catalog.operatorName(site.operatorId),
            displayID: site.code,
            city: site.location?.city?.nonBlankValue,
            status: StatusLabel(site),
            address: site.location?.address?.nonBlankValue,
            showsAddressPlaceholder: site.location != nil,
            createdAt: site.createdAt,
            updatedAt: site.updatedAt
        )
    }
}
