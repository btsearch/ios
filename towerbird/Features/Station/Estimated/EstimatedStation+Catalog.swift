import SwiftUI

extension Catalog {
    func title(for station: EstimatedStation) -> String {
        "\(operatorNameOrUnknown(station.operatorID)) \(station.title)"
    }

    func countryCode(of station: EstimatedStation) -> String? {
        station.named.countryCode ?? countryCode(forRegionID: station.named.regionId) ?? operatorInfo(station.operatorID)?.countryCode
    }

    func technologySummary(of station: EstimatedStation, nameFont: Font) -> AttributedString? {
        Self.technologySummary(of: station.cells.map { (rat: $0.rat, mhz: band($0.bandId)?.labelMhz) }, nameFont: nameFont)
    }

    func guestNetworks(of station: EstimatedStation) -> [SharedNetwork] {
        station.guestOperatorIDs
            .map { id in SharedNetwork(id: id, name: operatorInfo(id)?.name, brand: brand(forOperatorID: id)) }
            .sortedByBrand()
    }
}

extension StationIdentity {
    @MainActor
    init(_ station: EstimatedStation, hint: String, catalog: Catalog) {
        self.init(
            brand: catalog.brand(forOperatorID: station.operatorID),
            operatorName: catalog.operatorNameOrUnknown(station.operatorID),
            networkCode: station.sites.flatMap(\.plmns).first.map(Catalog.spacedNetworkCode),
            displayID: station.title,
            note: PlaceTitleNote(text: String(localized: "Estimated"), hint: hint),
            networks: catalog.guestNetworks(of: station),
            city: nil,
            status: nil,
            address: nil,
            showsAddressPlaceholder: false,
            createdAt: nil,
            updatedAt: nil
        )
    }
}

extension StationPlace {
    @MainActor
    init(_ station: EstimatedStation, isAtStation: Bool, catalog: Catalog) {
        let site = station.named
        self.init(
            coordinate: site.coordinate,
            isApproximate: !isAtStation,
            region: catalog.region(site.regionId)?.name,
            countryCode: catalog.countries.count > 1 ? catalog.countryCode(of: station) : nil,
            selection: site.selection,
            offersDirections: !site.hasTooFewReadings
        )
    }
}

extension StationHeroMap {
    @MainActor
    init(_ station: EstimatedStation, at point: EstimatedPoint, directions: [MeasuredDirection], showsRadius: Bool = true, catalog: Catalog) {
        let ring = EstimatedRing(point, brand: catalog.brand(forOperatorID:))
        self.init(
            coordinate: point.coordinate,
            directions: Set(directions.map { Azimuth($0.degrees) }),
            brand: catalog.brand(forOperatorID: station.operatorID),
            ring: .standard,
            estimate: Estimate(
                ring: .estimatedRing(colors: ring.colors, isDashed: ring.isDashed),
                radiusMeters: showsRadius ? station.named.radiusMeters : nil,
                spreads: Dictionary(directions.map { ($0.degrees, $0.wedgeDegrees) }, uniquingKeysWith: max)
            )
        )
    }
}
