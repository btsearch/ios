struct EstimatedCircle: Equatable, Sendable, Positioned {
    let latitude: Double
    let longitude: Double
    let radiusMeters: Double
    let color: UInt32
}

extension EstimatedCircle {
    init?(_ station: EstimatedStation, brand: (Int?) -> OperatorBrand) {
        let site = station.named
        guard let radius = site.radiusMeters else { return nil }
        self.init(latitude: site.latitude, longitude: site.longitude, radiusMeters: Double(radius), color: brand(station.operatorID).hex)
    }
}
