import Foundation

struct PlaceHeading: Hashable, Sendable {
    let title: String
    var region: String?
    var address: String?
}

struct PlaceLookup: Sendable {
    private let brands: [Int: OperatorBrand]
    private let regions: [Int: Region]
    private let sources: [OfficialSource]

    init(brands: [Int: OperatorBrand] = [:], regions: [Int: Region] = [:], sources: [OfficialSource] = []) {
        self.brands = brands
        self.regions = regions
        self.sources = sources
    }

    func brand(forOperatorID id: Int?) -> OperatorBrand {
        guard let id, let brand = brands[id] else { return .other }
        return brand
    }

    func countryCode(forRegionID id: Int?) -> String? {
        guard let id else { return nil }
        return regions[id]?.countryCode
    }

    func regionName(of place: any AddressedPlace) -> String? {
        place.region?.name ?? place.regionId.flatMap { regions[$0] }?.name
    }

    func title(of location: MapLocation) -> String {
        pinTitle(of: location) ?? Location.numberedTitle(location.id)
    }

    func title(of location: OfficialLocation) -> String {
        pinTitle(of: location) ?? numberedTitle(ofRegisterLocation: location.id, countryCode: location.countryCode)
    }

    func heading(of place: any AddressedPlace) -> PlaceHeading? {
        let region = regionName(of: place)
        guard let name = place.placeName else { return region.map { PlaceHeading(title: $0) } }
        return PlaceHeading(title: name, region: region, address: place.streetAddress)
    }

    private func pinTitle(of place: any AddressedPlace) -> String? {
        String.commaJoined(place.placeName, regionName(of: place)).nonBlankValue
    }

    private func numberedTitle(ofRegisterLocation id: Int, countryCode: String?) -> String {
        guard let source = sources.first(where: { $0.countryCode == countryCode && $0.publishesSites }) else { return Location.numberedTitle(id) }
        return String(localized: "\(source.shortName) site \(String(id))", comment: "A register location without an address, such as UKE site 1234")
    }
}
