import Foundation

struct StationCapabilities {
    let countryCode: String?
    let country: Country?
    let operatorInfo: Operator?
    let hasLocation: Bool
    let hasOwnSite: Bool
    let isInactive: Bool

    var showsEMFReports: Bool {
        hasLocation && hasOwnSite && operatorInfo?.primaryPlmn != nil && country?.hasEMFReports == true
    }

    var supportsTerrain: Bool {
        hasLocation && country?.capabilities?.terrainProfiles != nil
    }

    var receiverBounds: BBox? { country?.capabilities?.terrainProfiles?.receiverBounds }

    var readsRegister: Bool { country?.hasRegister == true }

    var acceptsSubmissions: Bool { !isInactive && (countryCode == nil || country?.acceptsSubmissions == true) }
}

extension Catalog {
    // The embedded operator has no conventions, so the catalog's copy comes first
    func operatorInfo(for station: Station) -> Operator? {
        operatorInfo(station.operatorId) ?? station.operatorInfo
    }

    func operatorName(for station: Station) -> String {
        operatorInfo(for: station)?.name ?? OperatorBrand.other.displayName
    }

    func title(for station: Station) -> String {
        "\(operatorName(for: station)) \(station.displayID)"
    }

    func countryCode(of station: Station) -> String? {
        station.location.flatMap { countryCode(of: $0) } ?? operatorInfo(for: station)?.countryCode
    }

    func countryCode(of location: Location) -> String? {
        location.countryCode ?? location.region?.countryCode ?? countryCode(forRegionID: location.regionId)
    }

    func countryCode(of site: OfficialSite) -> String? {
        site.location?.countryCode ?? operatorInfo(site.operatorId)?.countryCode
    }

    func officialSource(of site: OfficialSite) -> OfficialSource? {
        officialSource(in: countryCode(of: site), key: site.sourceKey)
    }

    func officialSource(of station: Station, linkedSite: OfficialSite?) -> OfficialSource? {
        officialSource(in: countryCode(of: station), key: linkedSite?.sourceKey)
    }

    nonisolated static var unnamedRegister: String { String(localized: "Register") }

    func registerName(of site: OfficialSite) -> String {
        officialSource(of: site)?.shortName ?? Self.unnamedRegister
    }

    func registerName(of station: Station, linkedSite: OfficialSite?) -> String {
        officialSource(of: station, linkedSite: linkedSite)?.shortName ?? Self.unnamedRegister
    }

    var sharedRegisterName: String {
        registerName(inCountries: countries.filter(\.hasRegister).map(\.code))
    }

    func registerName(inCountries codes: some Sequence<String>) -> String {
        let names = Set(codes.compactMap { officialSource(in: $0)?.shortName })
        if names.count == 1, let name = names.first { return name }
        return Self.unnamedRegister
    }

    func capabilities(of station: Station) -> StationCapabilities {
        let code = countryCode(of: station)
        return StationCapabilities(
            countryCode: code,
            country: country(code),
            operatorInfo: operatorInfo(for: station),
            hasLocation: station.location != nil,
            hasOwnSite: !station.isVirtual && station.siteId != nil,
            isInactive: station.status == .inactive
        )
    }

    func capabilities(of site: OfficialSite) -> StationCapabilities {
        let code = countryCode(of: site)
        return StationCapabilities(
            countryCode: code,
            country: country(code),
            operatorInfo: operatorInfo(site.operatorId),
            hasLocation: site.location != nil,
            hasOwnSite: true,
            isInactive: false
        )
    }

    func networksIDLabel(for station: Station) -> String? {
        guard let id = station.identifier(.networksId), !id.isEmpty else { return nil }
        return (identifierPrefix(.networksId, of: station) ?? "") + id
    }

    func identifierLabel(_ kind: StationIdentifierKind, of station: Station) -> String {
        kind.label(prefix: identifierPrefix(kind, of: station), operator: operatorInfo(for: station)?.shortLabel ?? OperatorBrand.other.displayName)
    }

    private func identifierPrefix(_ kind: StationIdentifierKind, of station: Station) -> String? {
        country(operatorInfo(for: station)?.countryCode ?? countryCode(of: station))?.conventions?.identifierPrefixes[kind.rawValue]
    }

    func title(for site: OfficialSite) -> String {
        [operatorName(site.operatorId), site.code].compactMap { $0 }.joined(separator: " ")
    }

    func ownerBrand(_ owner: StructureOwner) -> OperatorBrand? {
        if let brandId = owner.brandId { return brand(forBrandID: brandId) }
        return owner.operatorId.map { brand(forOperatorID: $0) }
    }

    func structureOwner(_ id: Int) -> StructureOwner? {
        structureOwners.values.joined().first { $0.id == id }
    }

    func sortedForLocation(_ stations: [Station]) -> [Station] {
        sortedByBrand(stations.filter { $0.status == .active }) + sortedByBrand(stations.filter { $0.status != .active })
    }
}

protocol Operated: Identifiable where ID: Comparable {
    var operatorId: Int? { get }
}

extension Station: Operated {}

extension OfficialSite: Operated {}

extension String {
    static var unknownOperator: String { String(localized: "Unknown operator") }
}
