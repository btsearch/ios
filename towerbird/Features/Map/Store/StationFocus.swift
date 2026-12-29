import CoreLocation

struct StationFocus: Equatable, Sendable {
    enum Origin: Equatable, Sendable {
        case pin, locationSheet, search
    }

    let locationID: Int
    let stationID: Int
    let origin: Origin
    var band: BandLabel.Key?

    var selection: MapSelection { .location(locationID) }
    var offersBack: Bool { origin == .locationSheet }
}

struct StationFocusMemory: Equatable {
    private struct KeptBand: Equatable {
        let stationID: Int
        let band: BandLabel.Key?
    }

    private(set) var focus: StationFocus?
    private(set) var location: Location?
    private var kept: KeptBand?

    func band(for stationID: Int) -> BandLabel.Key? {
        if let focus, focus.stationID == stationID { return focus.band }
        return kept?.stationID == stationID ? kept?.band : nil
    }

    mutating func open(_ stationID: Int, at locationID: Int, from origin: StationFocus.Origin, band: BandLabel.Key?) {
        kept = nil
        if location?.id != locationID { location = nil }
        focus = StationFocus(locationID: locationID, stationID: stationID, origin: origin, band: band)
    }

    mutating func close() {
        guard let focus else { return }
        kept = KeptBand(stationID: focus.stationID, band: focus.band)
        self.focus = nil
    }

    mutating func pickBand(_ key: BandLabel.Key?) {
        guard var picked = focus else { return }
        picked.band = key == picked.band ? nil : key
        focus = picked
    }

    mutating func didLoad(_ loaded: Location) {
        guard focus?.locationID == loaded.id else { return }
        location = loaded
    }

    mutating func clear() {
        kept = nil
        focus = nil
        location = nil
    }
}

struct FocusedWedges: Equatable, Positioned {
    let locationID: Int
    let latitude: Double
    let longitude: Double
    let brand: OperatorBrand
    let directions: [Azimuth]
}

extension FocusedWedges {
    init(location: Location, sectors: [Sector], brand: OperatorBrand) {
        self.init(
            locationID: location.id,
            latitude: location.latitude,
            longitude: location.longitude,
            brand: brand,
            directions: Azimuth.directions(of: sectors).sorted()
        )
    }
}
