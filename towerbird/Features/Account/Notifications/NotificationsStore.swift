import Foundation
import Observation
import SwiftUI

@MainActor
@Observable
final class NotificationsStore {
    private(set) var unreadCount = 0

    private let service: TowerbirdService
    private let auth: AuthManager
    @ObservationIgnored private var pollTask: Task<Void, Never>?
    @ObservationIgnored private var accountGeneration = 0

    private static let pollInterval = Duration.seconds(120)

    init(service: TowerbirdService, auth: AuthManager) {
        self.service = service
        self.auth = auth
        auth.observeAccount { [weak self] change in
            self?.reset()
            if case .signedIn = change { self?.startPolling() }
        }
    }

    private func refreshUnread() async {
        guard auth.isSignedIn else { return }
        let generation = accountGeneration
        if let count = try? await service.unreadCount(), generation == accountGeneration { unreadCount = count }
    }

    func startPolling() {
        guard auth.isSignedIn, pollTask == nil else { return }
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                guard let self else { return }
                await self.refreshUnread()
                try? await Task.sleep(for: Self.pollInterval)
            }
        }
    }

    func stopPolling() {
        pollTask?.cancel()
        pollTask = nil
    }

    private func reset() {
        stopPolling()
        accountGeneration &+= 1
        unreadCount = 0
    }

    func load(into list: CursorPager<AppNotification>) async {
        async let unread: Void = refreshUnread()
        let service = service
        await list.load { cursor in try await service.notifications(cursor: cursor) }
        await unread
    }

    func markRead(_ notification: AppNotification, in list: CursorPager<AppNotification>) async -> String? {
        guard !notification.isRead else { return nil }
        list.update(notification.id) { $0.isRead = true }
        unreadCount = max(unreadCount - 1, 0)
        do {
            try await service.markRead(notification.id)
            return nil
        } catch {
            list.update(notification.id) { $0 = notification }
            await refreshUnread()
            return error.localizedDescription
        }
    }

    func markAllRead(in list: CursorPager<AppNotification>) async -> String? {
        guard let bound = AppNotification.readBound(of: list.items ?? []) else { return nil }
        let previous = list.snapshot
        list.updateAll { $0.isRead = true }
        unreadCount = 0
        var failure: String?
        do {
            try await service.markAllRead(updatedBefore: bound)
        } catch {
            list.restore(previous)
            failure = error.localizedDescription
        }
        await refreshUnread()
        return failure
    }

    func delete(_ notification: AppNotification, from list: CursorPager<AppNotification>) async -> String? {
        await undoable(list) {
            withAnimation { list.remove(notification.id) }
            if !notification.isRead { unreadCount = max(unreadCount - 1, 0) }
        } request: {
            try await service.deleteNotification(notification.id)
        }
    }

    func clearAll(in list: CursorPager<AppNotification>) async -> String? {
        await undoable(list) {
            withAnimation { list.clear() }
            unreadCount = 0
        } request: {
            try await service.deleteAllNotifications()
        }
    }

    private func undoable(_ list: CursorPager<AppNotification>, change: () -> Void, request: () async throws -> Void) async -> String? {
        let previous = list.snapshot
        change()
        do {
            try await request()
            return nil
        } catch {
            list.restore(previous)
            await refreshUnread()
            return error.localizedDescription
        }
    }
}

extension AppNotification {
    private static let readBoundSlack: TimeInterval = 0.001

    // The device clock can be off, so this uses the server's timestamps
    static func readBound(of items: [AppNotification]) -> Date? {
        // A date from JSON can land a fraction of a millisecond below the server's own
        items.map { $0.updatedAt ?? $0.createdAt }.max()?.addingTimeInterval(readBoundSlack)
    }
}
