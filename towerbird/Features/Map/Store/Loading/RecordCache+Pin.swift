extension RecordCache {
    func pin(of selection: MapSelection, lookup: PlaceLookup) async throws -> MapPin? {
        switch selection {
        case let .location(id): MapPin(MapLocation(try await locations.value(for: id)), lookup: lookup)
        case let .register(id): MapPin(try await registerLocations.value(for: id), lookup: lookup)
        case .links, .plannedEMF, .estimatedSite, .userLocation: nil
        }
    }
}

private extension MapLocation {
    init(_ location: Location) {
        self.init(
            id: location.id,
            countryCode: location.countryCode,
            regionId: location.regionId,
            city: location.city,
            address: location.address,
            latitude: location.latitude,
            longitude: location.longitude,
            stations: location.stations?.map {
                Station(operatorId: $0.operatorId, status: $0.status, sectors: $0.sectors, guestOperatorIds: $0.guestOperatorIds, id: $0.id)
            }
        )
    }
}
