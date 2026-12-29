import Foundation
import Testing
@testable import towerbird

@MainActor
struct SearchFieldModelTests {
    private let server: Server

    init() throws {
        server = try Server.parse("\(UUID().uuidString.lowercased()).search-tests.invalid").get()
    }

    private func makeModel() -> SearchFieldModel {
        SearchFieldModel(server: server) { .database }
    }

    private func forgetRecents() {
        UserDefaults.standard.removeObject(forKey: server.storage.key(.recentSearches))
    }

    @Test func pickingValuesKeepsThePickerOpenAndTheTextTypedBefore() {
        let model = makeModel()
        model.updateText("Katowice rat:")

        model.pick("LTE")
        model.pick("NR")

        #expect(model.tokens == [SearchToken(key: "rat", values: ["LTE", "NR"])])
        #expect(model.picker?.savedText == "Katowice")
        #expect(model.text.isEmpty)
        #expect(model.query == "rat:LTE,NR Katowice")

        model.goBack()
        #expect(model.picker == nil)
        #expect(model.text == "Katowice ")
        #expect(model.query == "rat:LTE,NR Katowice")
    }

    @Test func aSingleValueClosesTheListAndBringsTheTextBack() {
        let model = makeModel()
        model.updateText("Katowice has_photo:")

        model.pick("true")

        #expect(model.tokens == [SearchToken(key: "has_photo", values: ["true"])])
        #expect(model.picker == nil)
        #expect(model.text == "Katowice ")
    }

    @Test func deletingTheTokenBeingPickedRestoresTheText() {
        let model = makeModel()
        model.updateText("band:800 ")
        model.updateText("Katowice rat:")
        model.pick("LTE")

        model.updateTokens([SearchToken(key: "band", values: ["800"])])

        #expect(model.picker == nil)
        #expect(model.text == "Katowice ")
        #expect(model.query == "band:800 Katowice")
    }

    @Test func clearingTheFieldWhilePickingDoesNotBringTheTextBack() {
        let model = makeModel()
        model.updateText("Katowice rat:")
        model.pick("LTE")

        model.updateTokens([])

        #expect(model.picker == nil)
        #expect(model.query.isEmpty)
    }

    @Test func curlyQuotesCloseAFilterOnceBothAreTyped() {
        let model = makeModel()
        model.updateText("city:„Nowy ")
        #expect(model.tokens.isEmpty)

        model.updateText("city:„Nowy Sącz” ")
        #expect(model.tokens == [SearchToken(key: "city", values: ["Nowy Sącz"])])
        #expect(model.text.isEmpty)
    }

    @Test func submittingFinishesTheLastFilterWithoutItsTrailingComma() {
        defer { forgetRecents() }
        let model = makeModel()
        model.updateText("Katowice rat:LTE,")

        model.submit()

        #expect(model.tokens == [SearchToken(key: "rat", values: ["LTE"])])
        #expect(model.text == "Katowice")
        #expect(model.recents == ["rat:LTE Katowice"])
    }

    @Test func recentsSkipShortTextAndKeepTheNewestFiveOnce() {
        defer { forgetRecents() }
        let model = makeModel()
        for text in ["ab", "Opole", "Gliwice", "Zabrze", "Bytom", "Tychy", "Rybnik", "Zabrze"] {
            model.updateText(text)
            model.submit()
        }

        #expect(model.recents == ["Zabrze", "Rybnik", "Tychy", "Bytom", "Gliwice"])
        #expect(makeModel().recents == model.recents)
    }
}
