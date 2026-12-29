import Foundation
import Testing
@testable import towerbird

@MainActor
struct SearchValueOptionsTests {
    @Test func regionLodzFindsLodzkieWithoutPolishLetters() throws {
        let catalog = try makeCatalog(["regions": #"[{"id":1,"countryCode":"PL","code":"LD","name":"Łódzkie"},{"id":2,"countryCode":"PL","code":"MAZ","name":"Mazowieckie"}]"#])
        let region = try #require(SearchKeyword.named("region"))
        let options = SearchValueOptions.options(for: region, catalog: catalog)

        #expect(options.map(\.value) == ["LD", "MAZ"])
        #expect(SearchValueOptions.filtered(options, by: "maz").map(\.value) == ["MAZ"])
        #expect(SearchValueOptions.filtered(options, by: "lodz").map(\.value) == ["LD"])
    }
}
