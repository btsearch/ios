import Testing
@testable import towerbird

struct MapBasemapTests {
    @Test(arguments: [
        (AppSettings.Appearance.light, true, MapBasemap.light),
        (.dark, false, .dark),
        (.system, false, .light),
        (.system, true, .dark),
    ])
    func standardFollowsItsColoursAndAutomaticFollowsTheTheme(appearance: AppSettings.Appearance, prefersDark: Bool, expected: MapBasemap) {
        #expect(MapBasemap.resolve(.standard, appearance: appearance, prefersDark: prefersDark) == expected)
    }
}
