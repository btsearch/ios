import Testing
@testable import towerbird

struct ReportDraftTests {
    @Test
    func anotherReasonNeedsWords() {
        var draft = ReportDraft()
        #expect(!draft.canSend)

        draft.reason = .spam
        #expect(draft.canSend)

        draft.reason = .other
        draft.note = " \n "
        #expect(!draft.canSend)

        draft.note = " Fake address "
        #expect(draft.canSend)
        #expect(draft.trimmedNote == "Fake address")
    }
}
