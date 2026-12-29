import Foundation

enum MapLayer: String, CaseIterable {
    case azimuths
    // Raw value is the saved visibility key
    case microwaveLinks = "radiolines"
    case plannedEMF

    var minZoom: WritableKeyPath<MapLayerPreferences, Double> {
        switch self {
        case .azimuths: \.azimuthsMinZoom
        case .microwaveLinks: \.microwaveLinksMinZoom
        case .plannedEMF: \.plannedEMFMinZoom
        }
    }

    var defaultMinZoom: Double {
        switch self {
        case .azimuths: 14
        case .microwaveLinks: 8
        case .plannedEMF: 7
        }
    }

    var minZoomRange: ClosedRange<Double> {
        switch self {
        case .azimuths: 10...19
        case .microwaveLinks: 7...11
        case .plannedEMF: 7...12
        }
    }

    var countryCapability: KeyPath<Country, Bool>? {
        switch self {
        case .azimuths: nil
        case .microwaveLinks: \.hasMicrowaveLinks
        case .plannedEMF: \.hasEMFReports
        }
    }

    // Empty means the countries aren't known yet
    func isAvailable(in countries: [Country]) -> Bool {
        guard let countryCapability, !countries.isEmpty else { return true }
        return countries.contains { $0[keyPath: countryCapability] }
    }

    func isDrawn(at zoom: Double, with preferences: MapLayerPreferences) -> Bool {
        zoom >= preferences[keyPath: minZoom]
    }
}
