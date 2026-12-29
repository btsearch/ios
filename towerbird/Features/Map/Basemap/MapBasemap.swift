import os
import SwiftUI

enum MapBasemap: String {
    case light, dark, softLight, softDark, openStreetMap, openFreeMap, satellite, openTopoMap

    enum Style {
        case url(URL)
        case json(String)
    }

    static let defaultMaxZoom: Double = 20
    static let placeholderStyle = #"{"version":8,"sources":{},"layers":[]}"#
    private static let glyphs = "https://tiles.basemaps.cartocdn.com/fonts/{fontstack}/{range}.pbf"
    private static let openSansBold = ["Open Sans Bold", "Arial Unicode MS Regular"]
    private static let openSans = ["Open Sans Regular", "Arial Unicode MS Regular"]

    var isDark: Bool { self == .dark || self == .softDark || isImagery }
    var isImagery: Bool { self == .satellite }

    var background: UIColor {
        switch self {
        case .light: UIColor(hex: 0xFAFAF8)
        case .dark: UIColor(hex: 0x0E0E0E)
        case .softLight: UIColor(hex: 0xF6F3EC)
        case .softDark: UIColor(hex: 0x222428)
        case .openStreetMap, .openTopoMap: UIColor(hex: 0xF2EFE9)
        case .openFreeMap: UIColor(hex: 0xF8F4F0)
        case .satellite: UIColor(hex: 0x1C1C1C)
        }
    }

    var labelFonts: [String] {
        switch self {
        case .openFreeMap, .softLight, .softDark: ["Noto Sans Regular"]
        case .light, .dark, .openStreetMap, .satellite, .openTopoMap: Self.openSans
        }
    }

    var boldLabelFonts: [String] {
        switch self {
        case .openFreeMap, .softLight, .softDark: ["Noto Sans Bold"]
        case .light, .dark, .openStreetMap, .satellite, .openTopoMap: Self.openSansBold
        }
    }

    var maxZoom: Double {
        raster.map { Double($0.maxZoom) } ?? Self.defaultMaxZoom
    }

    var style: Style {
        switch self {
        case .light: .url(Server.official.web("map-styles/carto-light.json"))
        case .dark: .url(Server.official.web("map-styles/carto-dark.json"))
        case .openFreeMap: .url(URL(string: "https://tiles.openfreemap.org/styles/bright") ?? Server.official.webURL)
        case .softLight: .json(Self.json(SoftStyle(palette: .light, land: background.cssHex).document))
        case .softDark: .json(Self.json(SoftStyle(palette: .dark, land: background.cssHex).document))
        case .openStreetMap, .satellite, .openTopoMap: .json(rasterStyleJSON)
        }
    }

    var credit: MapCredit {
        switch self {
        case .light, .dark: MapCredits.carto
        case .openStreetMap: MapCredits.openStreetMap
        case .openFreeMap, .softLight, .softDark: MapCredits.openFreeMap
        case .satellite: MapCredits.satellite
        case .openTopoMap: MapCredits.openTopoMap
        }
    }

    static func resolve(_ style: AppSettings.MapStyle, appearance: AppSettings.Appearance, prefersDark: Bool) -> MapBasemap {
        let isDark = switch appearance {
        case .dark: true
        case .light: false
        case .system: prefersDark
        }
        switch style {
        case .standard: return isDark ? .dark : .light
        case .soft: return isDark ? .softDark : .softLight
        case .openStreetMap: return .openStreetMap
        case .openFreeMap: return .openFreeMap
        case .satellite: return .satellite
        case .openTopoMap: return .openTopoMap
        }
    }

    private struct Raster {
        let id: String
        let tiles: [String]
        let tileSize: Int
        let maxZoom: Int
    }

    private var raster: Raster? {
        switch self {
        case .openStreetMap:
            Raster(id: "osm", tiles: ["https://tile.openstreetmap.org/{z}/{x}/{y}.png"], tileSize: 256, maxZoom: 19)
        case .satellite:
            Raster(id: "esri-satellite", tiles: ["https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}"], tileSize: 256, maxZoom: 19)
        case .openTopoMap:
            Raster(id: "opentopomap", tiles: ["a", "b", "c"].map { "https://\($0).tile.opentopomap.org/{z}/{x}/{y}.png" }, tileSize: 256, maxZoom: 17)
        case .light, .dark, .softLight, .softDark, .openFreeMap:
            nil
        }
    }

    private var rasterStyleJSON: String {
        guard let raster else { return Self.placeholderStyle }
        return Self.json([
            "version": 8,
            "name": rawValue,
            "glyphs": Self.glyphs,
            "sources": [raster.id: ["type": "raster", "tiles": raster.tiles, "tileSize": raster.tileSize, "maxzoom": raster.maxZoom]],
            "layers": [
                ["id": "background", "type": "background", "paint": ["background-color": background.cssHex]],
                ["id": raster.id, "type": "raster", "source": raster.id],
            ],
        ])
    }

    private static func json(_ style: [String: Any]) -> String {
        do {
            return String(decoding: try JSONSerialization.data(withJSONObject: style), as: UTF8.self)
        } catch {
            Logger.map.error("Map style not built: \(error.localizedDescription)")
            return placeholderStyle
        }
    }
}

extension AppSettings {
    func basemap(in colorScheme: ColorScheme) -> MapBasemap {
        MapBasemap.resolve(mapStyle, appearance: mapAppearance, prefersDark: colorScheme == .dark)
    }
}

extension AppSettings.MapStyle {
    var hasVariants: Bool {
        MapBasemap.resolve(self, appearance: .light, prefersDark: false) != MapBasemap.resolve(self, appearance: .dark, prefersDark: true)
    }
}
