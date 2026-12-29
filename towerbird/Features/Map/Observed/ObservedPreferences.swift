import Foundation
import os

struct ObservedPreferences: Codable, Equatable {
    var showsTrails = false
    var showsEstimatedSites = true
    var showsMyTrails = false

    init() {}

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = ObservedPreferences()
        showsTrails = try container.decodeIfPresent(Bool.self, forKey: .showsTrails) ?? defaults.showsTrails
        showsEstimatedSites = try container.decodeIfPresent(Bool.self, forKey: .showsEstimatedSites) ?? defaults.showsEstimatedSites
        showsMyTrails = try container.decodeIfPresent(Bool.self, forKey: .showsMyTrails) ?? defaults.showsMyTrails
    }

    static func load() -> ObservedPreferences {
        guard let data = MapDefaults.observedPreferences else { return ObservedPreferences() }
        do {
            return try JSONDecoder().decode(ObservedPreferences.self, from: data)
        } catch {
            Logger.map.error("Saved measurement layers unreadable, using defaults: \(error.localizedDescription)")
            return ObservedPreferences()
        }
    }

    func save() {
        do {
            MapDefaults.observedPreferences = try JSONEncoder().encode(self)
        } catch {
            Logger.map.error("Measurement layers not saved: \(error.localizedDescription)")
        }
    }
}
