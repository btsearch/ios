import Testing
@testable import towerbird

struct OperatorNameSuggestionTests {
    @Test(arguments: [
        ("26002", "12345", "Bielsko-Biała - Mikuszowice", "X", "BielskoBiala_12345"),
        ("26002", "7", "Łódź", nil, "Lodz_7"),
        ("26002", "N123", "Katowice", "X", nil),
        ("26002", "123", nil, "X", nil),
        ("26003", "1862", "Katowice", "KAT_FRANCUSKA", "KAT_FRANCUSKA"),
        ("26002", "1", "Warszawa- Mokotów", nil, "Warszawa_1"),
        ("26002", "1", "Warszawa -Mokotów", nil, "Warszawa_1"),
        ("26002", "1", "Warszawa - Mokotów", nil, "Warszawa_1"),
        ("26002", "1", "Kędzierzyn-Koźle", nil, "KedzierzynKozle_1"),
    ] as [(String, String, String?, String?, String?)])
    func tMobileNamesSitesAfterTheCityOthersTakeThePartnersName(plmn: String, siteID: String, city: String?, partner: String?, expected: String?) {
        #expect(OperatorNameSuggestion.suggest(primaryPlmn: plmn, siteID: siteID, city: city, partnerName: partner) == expected)
    }
}
