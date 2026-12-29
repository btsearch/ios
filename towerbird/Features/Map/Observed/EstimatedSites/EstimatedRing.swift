import Foundation

struct EstimatedRing: Hashable, Sendable, Positioned {
    let id: Int
    let latitude: Double
    let longitude: Double
    let colors: [UInt32]
    let isDashed: Bool
    let accessibilityLabel: String

    var selection: MapSelection { .estimatedSite(id) }

    init(_ point: EstimatedPoint, brand: (Int?) -> OperatorBrand) {
        let sites = point.sites
        let brands = sites.flatMap(\.operatorIDs).uniqued().map(brand)
        let colors = brands.map(\.hex).uniqued()
        let names = brands.map(\.displayName).uniqued()
        let heading = point.stations.count == 1 ? [point.title, String(localized: "Estimated")] : [point.title]
        id = point.id
        latitude = point.coordinate.latitude
        longitude = point.coordinate.longitude
        self.colors = colors.isEmpty ? [OperatorBrand.other.hex] : colors
        isDashed = sites.contains { !$0.isPublic }
        accessibilityLabel = (heading + names).joined(separator: ", ")
    }
}
