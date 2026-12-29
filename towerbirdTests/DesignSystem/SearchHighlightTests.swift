import SwiftUI
import Testing
@testable import towerbird

@MainActor
struct SearchHighlightTests {
    private func markedParts(_ text: AttributedString) -> [String] {
        text.runs
            .filter { $0.inlinePresentationIntent == .stronglyEmphasized }
            .map { String(text[$0.range].characters) }
    }

    private func markedPart(_ text: String, _ candidates: String...) -> String? {
        markedParts(SearchHighlight.marked(text, firstOf: candidates)).first
    }

    private func match(_ field: String, _ value: String, type: String = "exact") -> SearchMatch {
        SearchMatch(field: field, value: value, type: type)
    }

    @Test func matchingFoldsPolishDiacriticsBothWays() {
        #expect(markedPart("Łódź", "lodz") == "Łódź")
        #expect(markedPart("Łódź", "łódź") == "Łódź")
        #expect(markedPart("Łódź", "ŁÓDŹ") == "Łódź")
        #expect(markedPart("ul. Śląska 3", "śLĄSKA") == "Śląska")
        #expect(markedPart("ul. Łódzka 12", "LODZKA") == "Łódzka")
        #expect(markedPart("Krakow", "Kraków") == "Krakow")
        #expect(markedPart("al. Żółkiewskiego", "zolkiewskiego") == "Żółkiewskiego")
    }

    @Test func aDecomposedAccentStaysInsideTheMark() {
        let decomposed = "Krako\u{301}w"

        #expect(markedPart(decomposed, "krakow") == decomposed)
        #expect(markedPart(decomposed, "krako") == "Krako\u{301}")
    }

    @Test func theAttributedStringKeepsTheTextAndMarksTheMatch() {
        let text = SearchHighlight.marked("ul. Łódzka 12", firstOf: ["lodzka"])

        #expect(String(text.characters) == "ul. Łódzka 12")
        let marked = text.runs.filter { $0.inlinePresentationIntent == .stronglyEmphasized }.map(\.range)
        #expect(marked.map { text.characters.distance(from: text.startIndex, to: $0.lowerBound) } == [4])
        #expect(marked.map { text.characters.distance(from: $0.lowerBound, to: $0.upperBound) } == [6])
        #expect(markedParts(SearchHighlight.marked("Katowice", firstOf: ["gliwice"])).isEmpty)
    }

    @Test func aPlaceMatchLooksForTheWholeTextThenEachWordLongestFirst() {
        #expect(SearchMarks(match: match("address", "ul. Francuska 101"), freeText: "Francuska 101").place == ["Francuska 101", "Francuska", "101"])

        let words = SearchMarks(match: match("address", "ul. Francuska 101"), freeText: "katowice francuska").place
        #expect(markedParts(SearchHighlight.marked("Katowice", firstOf: words)) == ["Katowice"])
        #expect(markedParts(SearchHighlight.marked("ul. Francuska 101", firstOf: words)) == ["Francuska"])

        let phrase = SearchMarks(match: match("address", "ul. Francuska 101"), freeText: "francuska 101").place
        #expect(markedParts(SearchHighlight.marked("ul. Francuska 101", firstOf: phrase)) == ["Francuska 101"])
    }

    @Test func nothingIsMarkedWithoutFreeTextOrAConfidentMatch() {
        let unmarked = [
            SearchMarks(match: match("city", "Katowice"), freeText: ""),
            SearchMarks(match: match("city", "Katowice"), freeText: "   "),
            SearchMarks(match: nil, freeText: "katowice"),
            SearchMarks(match: match("city", "Katowice", type: "similar"), freeText: "katowce"),
        ]

        for marks in unmarked {
            #expect(marks.siteID.isEmpty && marks.place.isEmpty && marks.networksID.isEmpty)
        }
    }

    @Test func eachPartOfThePlaceLineIsMarkedByTheWholeTextThenEachWord() throws {
        let line = try #require(StationRowLabel.placeLine(city: "Katowice", address: "ul. Francuska 1", marks: ["francuska katowice", "francuska", "katowice"]))

        #expect(String(line.characters) == "Katowice, ul. Francuska 1")
        #expect(markedParts(line) == ["Katowice", "Francuska"])
    }
}
