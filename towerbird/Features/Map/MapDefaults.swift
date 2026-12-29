import Foundation

enum MapDefaults {
    private static let layerPreferencesKey = "map.layers.preferences"
    private static let stationsKey = "map.layers.stations"
    private static let measureCircleKey = "map.measure.circle"
    private static let observedPreferencesKey = "map.observed.preferences"

    static var visibleLayers: Set<MapLayer> {
        get { Set(MapLayer.allCases.filter { store.bool(forKey: visibilityKey($0)) }) }
        set {
            for layer in MapLayer.allCases {
                store.set(newValue.contains(layer), forKey: visibilityKey(layer))
            }
        }
    }

    static var showsStations: Bool {
        get { store.object(forKey: stationsKey) as? Bool ?? true }
        set { store.set(newValue, forKey: stationsKey) }
    }

    static var layerPreferences: Data? {
        get { store.data(forKey: layerPreferencesKey) }
        set { store.set(newValue, forKey: layerPreferencesKey) }
    }

    static var observedPreferences: Data? {
        get { store.data(forKey: observedPreferencesKey) }
        set { store.set(newValue, forKey: observedPreferencesKey) }
    }

    static var showsMeasureCircle: Bool {
        get { store.bool(forKey: measureCircleKey) }
        set { store.set(newValue, forKey: measureCircleKey) }
    }

    private static var store: UserDefaults { .standard }

    private static func visibilityKey(_ layer: MapLayer) -> String {
        "map.layers.\(layer.rawValue)"
    }
}
