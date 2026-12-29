enum ObservationsState {
    case unknown, on, off
}

extension Catalog {
    var observations: ObservationsState {
        guard let settings else { return .unknown }
        return settings.features?.observations == true ? .on : .off
    }

    func sharesObservations(_ countryCode: String?) -> Bool {
        country(countryCode)?.sharesObservations ?? true
    }

    func showsMeasurements(in countryCode: String?) -> Bool {
        observations == .on && sharesObservations(countryCode)
    }

    func shownSightings(of station: Station) -> Sightings? {
        showsMeasurements(in: countryCode(of: station)) ? station.sightings : nil
    }
}
