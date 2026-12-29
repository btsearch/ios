import Foundation
import Testing
@testable import towerbird

struct MapLayerPreferencesTests {
    @Test(arguments: MapLayer.allCases)
    func eachLayerFollowsItsOwnMinimumZoom(layer: MapLayer) {
        var preferences = MapLayerPreferences()
        preferences[keyPath: layer.minZoom] = layer.minZoomRange.upperBound

        #expect(!layer.isDrawn(at: layer.minZoomRange.upperBound - 0.5, with: preferences))
        #expect(layer.isDrawn(at: layer.minZoomRange.upperBound, with: preferences))
    }

    @Test func settingsSavedBeforeASettingExistedStillLoadWithItsDefault() throws {
        let json = #"{"azimuthsMinZoom":16,"azimuthLength":900,"azimuthSpread":0}"#

        let loaded = try MapLayerPreferences.decodedOverDefaults(from: Data(json.utf8))

        var expected = MapLayerPreferences()
        expected.azimuthsMinZoom = 16
        expected.azimuthLength = 900
        expected.azimuthSpread = 0
        #expect(loaded == expected)
        #expect(loaded.showsAzimuthValues)
    }

    @Test func savedSettingsComeBackAsTheyWere() throws {
        var preferences = MapLayerPreferences()
        preferences.azimuthsMinZoom = 16
        preferences.azimuthLength = 900
        preferences.azimuthSpread = 0
        preferences.showsAzimuthValues = false
        preferences.microwaveLinksMinZoom = 10
        preferences.microwaveLinksLimit = 120
        preferences.plannedEMFMinZoom = 9
        preferences.stationsLimit = 300

        let restored = try MapLayerPreferences.decodedOverDefaults(from: JSONEncoder().encode(preferences))

        #expect(restored == preferences)
        #expect(restored != MapLayerPreferences())
    }
}
