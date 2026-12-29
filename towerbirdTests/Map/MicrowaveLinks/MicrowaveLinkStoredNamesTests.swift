import Foundation
import Testing
@testable import towerbird

struct MicrowaveLinkStoredNamesTests {
    @Test func theLayerVisibilityKeepsItsSavedKey() {
        let before = MapDefaults.visibleLayers
        defer { MapDefaults.visibleLayers = before }

        MapDefaults.visibleLayers = [.microwaveLinks]

        #expect(MapLayer.microwaveLinks.rawValue == "radiolines")
        #expect(UserDefaults.standard.bool(forKey: "map.layers.radiolines"))
    }

    @Test func theLayerSettingsKeepTheirSavedJSONKeys() throws {
        var preferences = MapLayerPreferences()
        preferences.microwaveLinksMinZoom = 10
        preferences.microwaveLinksLimit = 120

        let saved = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(preferences)) as? [String: Any])
        let loaded = try MapLayerPreferences.decodedOverDefaults(from: Data(#"{"radiolinesMinZoom":10,"radiolinesLimit":120}"#.utf8))

        #expect(saved["radiolinesMinZoom"] as? Double == 10)
        #expect(saved["radiolinesLimit"] as? Int == 120)
        #expect(loaded.microwaveLinksMinZoom == 10)
        #expect(loaded.microwaveLinksLimit == 120)
    }
}
