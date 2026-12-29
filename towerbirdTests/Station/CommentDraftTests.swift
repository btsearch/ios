import Foundation
import Testing
@testable import towerbird

@MainActor
struct CommentDraftTests {
    @Test func aRetryKeepsItsKeyUntilTheTextChanges() async {
        let draft = CommentDraft()
        draft.text = "Antenna moved"
        var keys: [String] = []
        for text in ["Antenna moved", "Antenna moved", "Antenna moved to the roof"] {
            draft.text = text
            let posted = await draft.post { _, _, key in
                keys.append(key)
                return nil
            }
            #expect(!posted)
        }

        #expect(keys.count == 3)
        #expect(keys[0] == keys[1])
        #expect(keys[2] != keys[0])
        #expect(draft.text == "Antenna moved to the roof", "a failed post keeps the draft")
    }

    @Test func aPhotoThatCannotBeReadIsDroppedAndReported() {
        let draft = CommentDraft()
        let ids = draft.reserveSlots(2)

        draft.complete(ids[0], with: nil)

        #expect(draft.photos.map(\.id) == [ids[1]])
        #expect(draft.hasUnreadablePhotos)
        #expect(!draft.canPost, "the other photo is still encoding")
    }

    @Test func photosStopAtTheAttachmentLimit() {
        let draft = CommentDraft()

        #expect(draft.reserveSlots(towerbird.Comment.maxAttachments + 2).count == towerbird.Comment.maxAttachments)
        #expect(draft.reserveSlots(1).isEmpty)
        #expect(draft.freeSlots == 0)
    }

    @Test func onlyTrimmedTextWithinTheLimitCanBePosted() {
        let draft = CommentDraft()
        draft.text = "   "
        #expect(!draft.canPost)

        draft.text = String(repeating: "a", count: towerbird.Comment.maxLength) + "  "
        #expect(draft.canPost)

        draft.text = String(repeating: "a", count: towerbird.Comment.maxLength + 1)
        #expect(draft.remaining == -1)
        #expect(!draft.canPost)
    }
}
