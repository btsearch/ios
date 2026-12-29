struct CoverageMarker: Equatable, Positioned {
    let selection: MapSelection
    let latitude: Double
    let longitude: Double
    let image: MarkerImage
    let accessibilityLabel: String
}

@MainActor
extension CoverageMarker {
    init(_ location: Location, catalog: Catalog) {
        let look = MarkerLook(stations: location.stations ?? []) { catalog.brand(forOperatorID: $0) }
        self.init(
            selection: .location(location.id),
            latitude: location.latitude,
            longitude: location.longitude,
            image: .pie(colors: look.brands.markerColors, ring: look.ring),
            accessibilityLabel: ([location.placeName ?? Location.numberedTitle(location.id)] + look.brands.drawingOrder.map(\.displayName)).joined(separator: ", ")
        )
    }

    init(_ point: EstimatedPoint, catalog: Catalog) {
        let ring = EstimatedRing(point) { catalog.brand(forOperatorID: $0) }
        self.init(
            selection: ring.selection,
            latitude: ring.latitude,
            longitude: ring.longitude,
            image: .estimatedRing(colors: ring.colors, isDashed: ring.isDashed),
            accessibilityLabel: ring.accessibilityLabel
        )
    }
}
