import Testing
@testable import towerbird

struct SearchQueryTests {
    private let mapKeywords = SearchKeyword.available(on: .map)

    @Test func finishedFiltersBecomeTokensAndAreSearchedWithTheText() {
        let parsed = SearchQuery.parse("rat:NR Katowice")

        #expect(parsed.tokens == [SearchToken(key: "rat", values: ["NR"])])
        #expect(parsed.text == "Katowice")
        #expect(SearchQuery.query(tokens: parsed.tokens, text: parsed.text) == "rat:NR Katowice")
    }

    @Test func aFilterStillBeingTypedStaysText() {
        let parsed = SearchQuery.parse("Katowice rat:NR,")

        #expect(parsed.tokens.isEmpty)
        #expect(parsed.text == "Katowice rat:NR,")
    }

    @Test func aMisspelledKeywordSuggestsTheRightOne() {
        #expect(SearchQuery.problem(in: "bnad: 800", keywords: mapKeywords) == .unknownKeyword(typed: "bnad", suggestion: "band"))
        #expect(SearchQuery.replacingKeyword(in: "bnad: 800", typed: "bnad", with: "band") == "band: 800")
        #expect(SearchQuery.problem(in: "band: 800", keywords: mapKeywords) == nil)
    }

    @Test func aValueTheKeywordCannotTakeIsReported() {
        #expect(SearchQuery.problem(in: "rat:6G", keywords: mapKeywords) == .invalidValue(key: "rat", value: "6G"))
        #expect(SearchQuery.problem(in: "has_photo:maybe", keywords: mapKeywords) == .invalidValue(key: "has_photo", value: "maybe"))
        #expect(SearchQuery.problem(in: "rat:lte", keywords: mapKeywords) == nil)
    }

    @Test func aTokenWithSpacesIsQuoted() {
        #expect(SearchToken(key: "city", values: ["Nowy Sącz"]).raw == #"city:"Nowy Sącz""#)
        #expect(SearchToken(key: "rat", values: ["LTE", "NR"]).raw == "rat:LTE,NR")
        #expect(SearchQuery.parse(#"city:"Nowy Sącz" Dworcowa"#).tokens == [SearchToken(key: "city", values: ["Nowy Sącz"])])
    }

    @Test func knownFiltersBecomeTokensAndTheRestStaysText() {
        let parsed = SearchQuery.parse("rat:LTE,NR warszawa band:800 foo:bar")

        #expect(parsed.tokens == [SearchToken(key: "rat", values: ["LTE", "NR"]), SearchToken(key: "band", values: ["800"])])
        #expect(parsed.text == "warszawa foo:bar")
    }

    @Test func quotedValuesKeepTheirSpacesAndRepeatedKeysMerge() {
        let parsed = SearchQuery.parse(#"city:"Nowy Sącz" rat:lte rat:nr,LTE has_photo:true has_photo:false"#)

        #expect(parsed.tokens == [
            SearchToken(key: "city", values: ["Nowy Sącz"]),
            SearchToken(key: "rat", values: ["lte", "nr"]),
            SearchToken(key: "has_photo", values: ["false"]),
        ])
        #expect(parsed.text == "")
        #expect(SearchQuery.query(tokens: parsed.tokens, text: " text ") == #"city:"Nowy Sącz" rat:lte,nr has_photo:false text"#)
    }

    @Test func theFreeTextIsWhatsLeftOnceKnownFiltersAreTakenOut() {
        #expect(SearchQuery.freeText(in: "rat:LTE warszawa  foo:bar band:800") == "warszawa foo:bar")
        #expect(SearchQuery.freeText(in: "rat:LTE") == "")
    }

    @Test func theValueBeingTypedIsToldApartFromTheFinishedOnes() throws {
        let rat = try #require(SearchKeyword.named("rat"))

        #expect(SearchQuery.context(of: "kraków rat:LTE, N", keywords: mapKeywords) == .value(keyword: rat, committed: ["LTE"], typed: "N", before: "kraków "))
    }

    @Test func pickedValuesMatchWhateverTheirCase() {
        #expect(SearchQuery.toggling("lte", in: ["LTE", "NR"]) == ["NR"])
        #expect(SearchQuery.toggling("GSM", in: ["LTE"]) == ["LTE", "GSM"])
        #expect(SearchQuery.adding(["nr", "GSM", "gsm"], to: ["NR"]) == ["NR", "GSM"])
    }

    @Test func aNoBreakSpaceSeparatesLikeASpace() {
        let parsed = SearchQuery.parse("rat:LTE\u{00A0}warszawa\u{00A0} praga")

        #expect(parsed.tokens == [SearchToken(key: "rat", values: ["LTE"])])
        #expect(parsed.text == "warszawa praga")
        #expect(SearchQuery.context(of: "kraków\u{00A0}ra", keywords: mapKeywords) == .word("ra"))
        #expect(SearchQuery.hasUnclosedQuote("city:\u{00A0}\"Nowy"))
    }
}
