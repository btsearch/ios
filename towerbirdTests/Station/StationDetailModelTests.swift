import Foundation
import Testing
@testable import towerbird

@MainActor
struct StationDetailModelTests {
    @Test func aPostedCommentThatIsAlreadyListedShowsOnce() async throws {
        let earlier = #"{"id":"c1","content":"New antennas","createdAt":"2026-03-01T10:00:00Z"}"#
        let posted = #"{"id":"c2","content":"Antenna moved","createdAt":"2026-03-02T10:00:00Z"}"#
        let accounts = try SwitchingAccounts("comment-repeat-tests.invalid") { request, _ in
            request.httpMethod == "POST" ? (200, #"{"data":\#(posted)}"#) : (200, #"{"data":[\#(earlier),\#(posted)]}"#)
        }
        await accounts.signIn(as: "a")
        let model = StationDetailModel(stationID: 1862, cached: nil)
        await model.loadComments(service: accounts.service, revision: .init())
        #expect(model.comments?.value?.map(\.id) == ["c1", "c2"])

        model.commentDraft.text = "Antenna moved"
        let isPosted = await model.postComment(service: accounts.service)

        #expect(isPosted)
        #expect(model.comments?.value?.map(\.id) == ["c2", "c1"])
    }

    @Test func aFailedReloadKeepsTheCommentsOnlyForTheSameAccount() async throws {
        let isFailing = SwitchingAccounts.Switch()
        let accounts = try SwitchingAccounts("comment-stale-tests.invalid") { _, _ in
            isFailing.isOn ? (500, "{}") : (200, #"{"data":[{"id":"c1","content":"Spam","createdAt":"2026-03-01T10:00:00Z"}]}"#)
        }
        await accounts.signIn(as: "a")
        let model = StationDetailModel(stationID: 1862, cached: nil)
        await model.loadComments(service: accounts.service, revision: .init())
        isFailing.isOn = true

        await model.loadComments(service: accounts.service, revision: .init(change: 1))
        #expect(model.comments?.value?.count == 1)

        await model.loadComments(service: accounts.service, revision: .init(account: 1))
        #expect(model.comments?.failureMessage != nil)
    }

    @Test func aMentionIsRevealedOnceAndOnlyAfterTheCommentsLoad() async throws {
        let accounts = try SwitchingAccounts("comment-mention-tests.invalid") { _, _ in
            (200, #"{"data":[{"id":"c1","content":"@a","createdAt":"2026-03-01T10:00:00Z"}]}"#)
        }
        await accounts.signIn(as: "a")
        let model = StationDetailModel(stationID: 1862, cached: nil, mentionedComment: "c1")
        #expect(model.tab == .comments)
        #expect(model.commentToReveal == nil)

        await model.loadComments(service: accounts.service, revision: .init())
        #expect(model.commentToReveal == "c1")

        let highlight = Task { await model.highlightMention() }
        await Task.yield()
        #expect(model.highlightedComment == "c1")
        #expect(model.commentToReveal == nil)
        highlight.cancel()
        await highlight.value
        #expect(model.highlightedComment == nil)

        await model.loadComments(service: accounts.service, revision: .init(change: 1))
        #expect(model.commentToReveal == nil)
    }

    @Test func leavingTheCommentsGivesUpOnTheMention() {
        let model = StationDetailModel(stationID: 1862, cached: nil, mentionedComment: "c1")

        model.tab = .details
        model.tab = .comments

        #expect(model.mentionedComment == nil)
    }
}
