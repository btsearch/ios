import Observation
import SwiftUI

@MainActor
@Observable
final class AppSettings {
    enum Appearance: String, CaseIterable, Identifiable {
        case system, light, dark
        var id: String { rawValue }
        var title: String {
            switch self {
            case .system: String(localized: "Automatic")
            case .light: String(localized: "Light")
            case .dark: String(localized: "Dark")
            }
        }
        var colorScheme: ColorScheme? {
            switch self {
            case .system: nil
            case .light: .light
            case .dark: .dark
            }
        }
    }

    enum MapStyle: String, CaseIterable, Identifiable {
        case standard, soft, openStreetMap, openFreeMap, satellite, openTopoMap
        var id: String { rawValue }
        var title: String {
            switch self {
            case .standard: String(localized: "Standard")
            case .soft: String(localized: "map-style-soft", defaultValue: "Soft", comment: "Map style with calm colors")
            case .openStreetMap: "OpenStreetMap"
            case .openFreeMap: "OpenFreeMap"
            case .satellite: String(localized: "map-style-satellite", defaultValue: "Satellite", comment: "Map style")
            case .openTopoMap: "OpenTopoMap"
            }
        }
    }

    var appearance: Appearance {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    var mapStyle: MapStyle {
        didSet { defaults.set(mapStyle.rawValue, forKey: Keys.mapStyle) }
    }

    var mapAppearance: Appearance {
        didSet { defaults.set(mapAppearance.rawValue, forKey: Keys.mapAppearance) }
    }

    var coordinateFormat: CoordinateFormat {
        didSet { defaults.set(coordinateFormat.rawValue, forKey: Keys.coordinateFormat) }
    }

    var directionsApp: DirectionsApp {
        didSet { defaults.set(directionsApp.rawValue, forKey: Keys.directionsApp) }
    }

    var units: UnitSystem {
        didSet { defaults.set(units.rawValue, forKey: Keys.units) }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        appearance = defaults.stored(Keys.appearance) ?? .system
        let storedMapStyle = defaults.string(forKey: Keys.mapStyle) ?? ""
        mapStyle = MapStyle(rawValue: storedMapStyle) ?? (storedMapStyle == "hybrid" ? .satellite : .standard)
        mapAppearance = defaults.stored(Keys.mapAppearance) ?? .system
        coordinateFormat = defaults.stored(Keys.coordinateFormat) ?? .decimal
        directionsApp = defaults.stored(Keys.directionsApp) ?? .apple
        units = defaults.stored(Keys.units) ?? .metric
    }

    private enum Keys {
        static let appearance = "settings.appearance"
        static let mapStyle = "settings.mapStyle"
        static let mapAppearance = "settings.mapAppearance"
        static let coordinateFormat = "settings.coordinateFormat"
        static let directionsApp = "settings.directionsApp"
        static let units = "settings.units"
    }
}

private extension UserDefaults {
    func stored<Value: RawRepresentable<String>>(_ key: String) -> Value? {
        string(forKey: key).flatMap(Value.init(rawValue:))
    }
}
