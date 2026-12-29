import CoreLocation

extension LinkedStation {
    func title(of station: Station?, from site: CLLocationCoordinate2D, units: UnitSystem) -> String {
        if isMatched { return String(localized: "Matched to this station") }
        guard let coordinate = station?.location?.coordinate else { return String(localized: "This may be the station") }
        let distance = Formatting.distance(Geodesy.distance(site, coordinate), units: units)
        return String(localized: "This may be the station, \(distance) away")
    }
}
