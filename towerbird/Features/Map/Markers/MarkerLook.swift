struct MarkerLook: Hashable, Sendable {
    let brands: [OperatorBrand]
    var ring = MarkerRing.standard

    func dot(isSelected: Bool) -> MarkerImage {
        .dot(colors: brands.markerColors, ring: ring, isSelected: isSelected)
    }
}

protocol MarkedStation {
    var operatorId: Int? { get }
    var guestOperatorIds: [Int]? { get }
    var markerStatus: StationStatus? { get }
}

extension MarkerLook {
    init(stations: [some MarkedStation], brand: (Int?) -> OperatorBrand) {
        brands = stations.map { brand($0.operatorId) } + stations.flatMap { ($0.guestOperatorIds ?? []).map { brand($0) } }
        ring = MarkerRing(statuses: stations.map(\.markerStatus))
    }
}

extension MapLocation.Station: MarkedStation {
    var markerStatus: StationStatus? { status }
}

extension Station: MarkedStation {
    var markerStatus: StationStatus? { status }
}
