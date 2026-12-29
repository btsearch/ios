import Foundation
import Testing
@testable import towerbird

struct JoinedPartsTests {
    @Test func missingPartsLeaveNoGapBehind() {
        #expect(String.gapJoined(nil, "PCI 1", " ", "TAC 2") == "PCI 1\u{2003}TAC 2")
        #expect(String.commaJoined("Katowice", "", nil) == "Katowice")
        #expect(AttributedString.gapJoined([nil, AttributedString("1.2 km"), AttributedString(), AttributedString("23 GHz")]) == AttributedString("1.2 km\u{2003}23 GHz"))
    }

    @Test func voiceOverPausesBetweenParts() {
        #expect(String.gapJoined("PCI 1", "TAC 2").spokenWithCommas == "PCI 1, TAC 2")
    }
}
