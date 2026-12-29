import Testing
@testable import towerbird

struct StructureSummaryTests {
    private func summary(_ type: String?, owner: String? = nil, note: String?, language: StructureNotes.Language = .pl) -> StructureSummary {
        StructureSummary(Structure(
            type: type.map(StructureType.init(rawValue:)),
            owner: owner.map { StructureOwner(id: 1, countryCode: "PL", name: $0, brandId: nil, operatorId: nil) },
            note: note
        ), language: language)
    }

    private func title(_ type: String) -> String {
        StructureType(rawValue: type).title
    }

    @Test func aNoteThatNamesTheTypeStandsForIt() {
        let cases: [(type: String, owner: String?, note: String)] = [
            ("church", nil, "Kościół Mariacki"),
            ("church", nil, "wieża Bazyliki Mariackiej"),
            ("church", "PGE", "kosciol pw. św. Anny"),
            ("chimney", nil, "Komin stalowy"),
            ("latticeTower", "On Tower", "Wieża kratowa 40 m"),
            ("latticeTower", nil, "Wieża kratowa 40 m"),
            ("tower", nil, "Wieża"),
        ]

        for (type, owner, note) in cases {
            let line = summary(type, owner: owner, note: note)
            #expect(line.typeText == note)
            #expect(line.owner == owner)
            #expect(line.note == nil)
        }
    }

    @Test func aNonBreakingSpaceInANoteCountsAsASpace() {
        let line = summary("latticeTower", note: "Wieża\u{00A0}kratowa 40 m")

        #expect(line.typeText == "Wieża\u{00A0}kratowa 40 m")
        #expect(line.note == nil)
    }

    @Test func anEnglishNoteThatGoesOnFromTheTypeJoinsIt() {
        let line = summary("latticeTower", note: "Near the A4", language: .en)

        #expect(line.typeText == "\(title("latticeTower")) near the A4")
        #expect(line.note == nil)
    }

    @Test func aFormerNameGoesNextToTheOwnerOrStaysApart() {
        let bracketed = summary("rooftop", owner: "PGE", note: "(dawniej ZKE S.A.)")
        #expect(bracketed.typeText == title("rooftop"))
        #expect(bracketed.owner == "PGE (dawniej ZKE S.A.)")
        #expect(bracketed.note == nil)

        let bare = summary("rooftop", owner: "Cellnex", note: "dawniej  Polkomtel")
        #expect(bare.owner == "Cellnex (dawniej  Polkomtel)")
        #expect(bare.note == nil)

        let ownerless = summary("latticeTower", note: "dawniej Centertel NMT")
        #expect(ownerless.typeText == title("latticeTower"))
        #expect(ownerless.owner == nil)
        #expect(ownerless.note == "dawniej Centertel NMT")
    }

    @Test func aNoteNamingNoTypeStaysApart() {
        for note in ["Wieżowiec Alfa", "PKP"] {
            let line = summary("tower", note: note)
            #expect(line.typeText == title("tower"))
            #expect(line.note == note)
        }
    }
}
