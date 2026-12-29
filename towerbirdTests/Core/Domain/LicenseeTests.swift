import Testing
@testable import towerbird

struct LicenseeTests {
    @Test(arguments: [
        ("T-MOBILE POLSKA S.A.", "T-Mobile Polska S.a."),
        ("ŚLĄSKA SIEĆ", "Śląska Sieć"),
    ])
    func aNameIsCapitalizedAfterSpacesAndHyphensOnly(_ name: String, _ shown: String) {
        #expect(Licensee(id: 1, name: name, operatorId: nil, brandId: nil).displayName == shown)
    }
}
