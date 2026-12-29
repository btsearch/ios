import Foundation

extension TowerbirdService {
    func notifications(cursor: String?) async throws -> Page<AppNotification> {
        var query = [URLQueryItem(name: "limit", value: String(PageLimit.notifications))]
        query.add("cursor", cursor)
        return try await api.page(Endpoint(.get, "/notifications", query: query, auth: .required), as: AppNotification.self)
    }

    func deleteNotification(_ id: String) async throws {
        try await api.send(Endpoint(.delete, "/notifications/\(id)"))
    }

    func deleteAllNotifications() async throws {
        try await api.send(Endpoint(.delete, "/notifications"))
    }

    func unreadCount() async throws -> Int {
        try await api.data(Endpoint(.get, "/notifications/unread-count", auth: .required), as: Count.self).count
    }

    func markRead(_ id: String) async throws {
        try await api.send(Endpoint(.put, "/notifications/\(id)/read"))
    }

    // `updatedBefore` keeps newer notifications unread
    func markAllRead(updatedBefore: Date?) async throws {
        var query: [URLQueryItem] = []
        query.add("updatedBefore", updatedBefore.map(APIDate.string))
        try await api.send(Endpoint(.put, "/notifications/read", query: query))
    }
}

private struct Count: Decodable, Sendable { let count: Int }
