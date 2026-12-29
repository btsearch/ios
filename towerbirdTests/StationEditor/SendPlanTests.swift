import Testing
@testable import towerbird

@Suite @MainActor
struct SendPlanTests {
    private let catalog = EditFixtures.catalog()

    @Test func anUpdateSendsOnlyAValidChangeAndARemovalOnlyItsNote() {
        let station = EditFixtures.station(
            cells: [EditFixtures.cell(1, .lte, ["bandId": 1, "tac": 53303, "enbid": 100, "clid": 1, "pci": 10])],
            sectors: [(11, 0)],
            extra: ["notes": "Roof"]
        )
        let draft = EditFixtures.draft(station, catalog: catalog)
        let sending = SubmissionSending()
        func plan() -> SendPlan {
            SendPlan(draft: draft, delivery: .submit, sending: sending, rules: catalog.cellRules(for: draft))
        }
        #expect(!plan().canSend)
        #expect(!plan().isDirty)

        draft.setReviewerNote("Seen from the street")
        #expect(!plan().canSend)
        #expect(plan().isDirty)

        draft.setAction(.delete)
        #expect(plan().canSend)

        draft.setAction(.update)
        draft.setAzimuth("400", forSectorID: Sector.storedKey(11))
        #expect(plan().changeCount == 1)
        #expect(!plan().canSend)

        draft.setAzimuth("40", forSectorID: Sector.storedKey(11))
        #expect(plan().canSend)
    }
}
