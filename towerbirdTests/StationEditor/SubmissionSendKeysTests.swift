import Foundation
import Testing
@testable import towerbird

struct SubmissionSendKeysTests {
    private let body = Data(#"[{"action":"update"}]"#.utf8)

    @Test func aBodyKeepsItsKeyUntilTheServerAnswers() {
        var keys = SubmissionSendKeys()
        let first = keys.key(for: body)
        let resent = keys.key(for: body)
        let other = keys.key(for: Data(#"[{"action":"delete"}]"#.utf8))
        keys.forget(body)
        let afterAnswer = keys.key(for: body)

        #expect(resent == first)
        #expect(other != first)
        #expect(afterAnswer != first)
    }

    @Test func aKeptKeyIsUsedAgainUnlessTheBodyWasSentSince() {
        var closed = SubmissionSendKeys()
        let kept = closed.key(for: body)
        var reopened = SubmissionSendKeys()
        reopened.restore(closed.unanswered)
        let restored = reopened.key(for: body)
        var sentSince = SubmissionSendKeys()
        let current = sentSince.key(for: body)
        sentSince.restore(closed.unanswered)
        let afterRestoring = sentSince.key(for: body)

        #expect(restored == kept)
        #expect(afterRestoring == current)
    }

    @Test func aKeyTheServerNoLongerRemembersIsReplaced() {
        var keys = SubmissionSendKeys()
        keys.restore([body.sha256Hex: SubmissionSendKeys.Attempt(key: "old", firstSent: .now.addingTimeInterval(-25 * 3600))])
        #expect(keys.unanswered.isEmpty)

        let key = keys.key(for: body)

        #expect(key != "old")
    }
}
