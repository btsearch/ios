import Foundation
import Observation

@MainActor
@Observable
final class ContentActions {
    enum Action: Hashable {
        case report(ReportSubject)
        case hide(Comment.ID, author: UserRef?)
        case block(UserRef)
        case unblock(UserRef)

        fileprivate var author: UserRef? {
            switch self {
            case let .report(subject): subject.author
            case let .hide(_, author): author
            case let .block(user), let .unblock(user): user
            }
        }
    }

    enum Undoable: Hashable {
        case hidden(Comment.ID)
        case blocked(UserRef)
    }

    var awaitingSignIn: Action?
    var reported: ReportSubject?
    var blocking: UserRef?
    var errorMessage: String?
    private(set) var undoable: Undoable?
    @ObservationIgnored private var blockedAfterReport: UserRef?

    func start(_ action: Action, auth: AuthManager, store: ModerationStore) async {
        guard auth.holdsReportingScopes else {
            awaitingSignIn = action
            return
        }
        if let author = action.author, author.id == auth.accountID { return }
        switch action {
        case let .report(subject): reported = subject
        case let .hide(id, _): await hide(id, in: store)
        case let .block(user): blocking = user
        case let .unblock(user): await unblock(user, in: store)
        }
    }

    func offerBlock(of user: UserRef) {
        blockedAfterReport = user
        reported = nil
    }

    func reportDidClose() {
        blocking = blockedAfterReport
        blockedAfterReport = nil
    }

    func block(_ user: UserRef, in store: ModerationStore) async {
        await perform { try await store.setBlocked(true, userID: user.id) } onSuccess: { undoable = .blocked(user) }
    }

    func undo(_ change: Undoable, in store: ModerationStore) async {
        undoable = nil
        await perform {
            switch change {
            case let .hidden(id): try await store.setHidden(false, HiddenContent.ID(kind: .comment, targetID: id))
            case let .blocked(user): try await store.setBlocked(false, userID: user.id)
            }
        }
    }

    func undoDidExpire(_ change: Undoable) {
        if undoable == change { undoable = nil }
    }

    private func hide(_ id: Comment.ID, in store: ModerationStore) async {
        await perform { try await store.setHidden(true, HiddenContent.ID(kind: .comment, targetID: id)) } onSuccess: { undoable = .hidden(id) }
    }

    private func unblock(_ user: UserRef, in store: ModerationStore) async {
        await perform { try await store.setBlocked(false, userID: user.id) } onSuccess: { undoable = nil }
    }

    private func perform(_ request: () async throws -> Void, onSuccess: () -> Void = {}) async {
        do {
            try await request()
            onSuccess()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
