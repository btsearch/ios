import Foundation

private struct ReportBody: Encodable, Sendable {
    let targetType: String
    let targetId: String
    let reason: ReportReason
    let note: String?
}

extension TowerbirdService {
    func report(_ target: ReportTarget, reason: ReportReason, note: String?) async throws {
        try await api.send(Endpoint.json(.post, "/reports", body: ReportBody(targetType: target.type, targetId: target.id, reason: reason, note: note)))
    }

    func blockedUsers() async throws -> [BlockedUser] {
        try await api.data(Endpoint(.get, "/me/blocked-users", auth: .required))
    }

    func setBlocked(_ blocked: Bool, userID: UserRef.ID) async throws {
        try await api.send(Endpoint(blocked ? .put : .delete, "/me/blocked-users/\(userID.urlPathSegment)"))
    }

    func hiddenContent() async throws -> [HiddenContent] {
        try await api.data(Endpoint(.get, "/me/hidden-content", auth: .required))
    }

    func setHidden(_ hidden: Bool, _ content: HiddenContent.ID) async throws {
        try await api.send(Endpoint(hidden ? .put : .delete, "/me/hidden-content/\(content.kind.rawValue)/\(content.targetID.urlPathSegment)"))
    }
}
