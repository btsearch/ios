import Foundation
import os

struct MapLayerPreferences: Codable, Equatable, Sendable {
    var azimuthsMinZoom = MapLayer.azimuths.defaultMinZoom
    var azimuthLength: Double = 200
    var azimuthSpread: Double = 60
    var showsAzimuthValues = true
    var microwaveLinksMinZoom = MapLayer.microwaveLinks.defaultMinZoom
    var microwaveLinksLimit: Int = 500
    var plannedEMFMinZoom = MapLayer.plannedEMF.defaultMinZoom
    var stationsLimit: Int = TowerbirdService.maxMapLocations

    static let azimuthLengthRange: ClosedRange<Double> = 50...3000
    static let azimuthSpreadRange: ClosedRange<Double> = 0...120
    static let microwaveLinksLimitRange: ClosedRange<Double> = 10...Double(TowerbirdService.maxMicrowaveLinks)
    static let stationsLimitRange: ClosedRange<Double> = 10...Double(TowerbirdService.maxMapLocations)

    // Raw values are the saved JSON keys
    private enum CodingKeys: String, CodingKey {
        case azimuthsMinZoom, azimuthLength, azimuthSpread, showsAzimuthValues
        case microwaveLinksMinZoom = "radiolinesMinZoom"
        case microwaveLinksLimit = "radiolinesLimit"
        case plannedEMFMinZoom, stationsLimit
    }

    static func decodedOverDefaults(from data: Data) throws -> MapLayerPreferences {
        let defaults = try JSONSerialization.jsonObject(with: JSONEncoder().encode(MapLayerPreferences())) as? [String: Any] ?? [:]
        let saved = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let merged = try JSONSerialization.data(withJSONObject: defaults.merging(saved) { $1 })
        return try JSONDecoder().decode(MapLayerPreferences.self, from: merged)
    }

    static func load() -> MapLayerPreferences {
        guard let data = MapDefaults.layerPreferences else { return MapLayerPreferences() }
        do {
            return try decodedOverDefaults(from: data)
        } catch {
            Logger.map.error("Saved layer settings unreadable, using defaults: \(error.localizedDescription)")
            return MapLayerPreferences()
        }
    }

    func save() {
        do {
            MapDefaults.layerPreferences = try JSONEncoder().encode(self)
        } catch {
            Logger.map.error("Layer settings not saved: \(error.localizedDescription)")
        }
    }
}
