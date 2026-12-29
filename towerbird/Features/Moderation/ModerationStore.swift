import Observation

@MainActor
@Observable
final class ModerationStore {
    struct Revision: Hashable {
        var account = 0
        var change = 0
    }

    private(set) var revision = Revision()
    private(set) var lastShownComment: Comment.ID?
    private var hiddenComments: Set<Comment.ID> = []
    private var blockedUsers: Set<UserRef.ID> = []

    private let service: TowerbirdService

    init(service: TowerbirdService, auth: AuthManager) {
        self.service = service
        auth.observeAccount { [weak self] _ in self?.reset() }
    }

    func shows(_ comment: Comment, by author: UserRef?) -> Bool {
        if let author, hasBlocked(author.id) { return false }
        return !hiddenComments.contains(comment.id)
    }

    func hasBlocked(_ userID: UserRef.ID) -> Bool {
        blockedUsers.contains(userID)
    }

    func hasBlocked(_ profile: UserProfile) -> Bool {
        profile.isBlocked == true || hasBlocked(profile.id)
    }

    func report(_ target: ReportTarget, reason: ReportReason, note: String?) async throws {
        try await service.report(target, reason: reason, note: note)
        if case let .comment(id) = target { hiddenComments.insert(id) }
    }

    func setBlocked(_ blocked: Bool, userID: UserRef.ID) async throws {
        try await service.setBlocked(blocked, userID: userID)
        if blocked {
            blockedUsers.insert(userID)
        } else {
            blockedUsers.remove(userID)
        }
        lastShownComment = nil
        revision.change &+= 1
    }

    func setHidden(_ hidden: Bool, _ content: HiddenContent.ID) async throws {
        try await service.setHidden(hidden, content)
        guard content.kind == .comment else { return }
        if hidden {
            hiddenComments.insert(content.targetID)
        } else {
            hiddenComments.remove(content.targetID)
            lastShownComment = content.targetID
            revision.change &+= 1
        }
    }

    private func reset() {
        hiddenComments = []
        blockedUsers = []
        lastShownComment = nil
        revision.account &+= 1
    }
}
