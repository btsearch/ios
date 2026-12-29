import Foundation
import Testing
@testable import towerbird

@MainActor
struct NotificationsStoreTests {
    @Test
    func signingInAgainDropsTheOldAccountsCountAndAsksForTheNewOne() async throws {
        let accounts = try SwitchingAccounts("unread-tests.invalid", unreadCounts: ["a": 3, "b": 7])
        let notifications = NotificationsStore(service: accounts.service, auth: accounts.auth)
        defer { notifications.stopPolling() }
        await accounts.signIn(as: "a")
        try await waitUntil { notifications.unreadCount == 3 }

        await accounts.signIn(as: "b")
        try await waitUntil { notifications.unreadCount == 7 }

        await accounts.signIn(as: "unreachable")
        #expect(notifications.unreadCount == 0)
    }

    private static func signedIn(_ host: String, deletionStatus: Int) async throws -> (accounts: SwitchingAccounts, store: NotificationsStore, list: CursorPager<AppNotification>) {
        let accounts = try SwitchingAccounts(host, unreadCounts: ["a": 1]) { request, _ in
            if request.httpMethod == "DELETE" { return (deletionStatus, "{}") }
            return (200, #"""
                {"data":[{"id":"unread","type":"stationPhotosAdded","isRead":false,"createdAt":"2026-03-02T10:00:00Z"},
                         {"id":"read","type":"submissionAccepted","isRead":true,"createdAt":"2026-03-01T10:00:00Z"}]}
                """#)
        }
        let store = NotificationsStore(service: accounts.service, auth: accounts.auth)
        await accounts.signIn(as: "a")
        try await waitUntil { store.unreadCount == 1 }
        store.stopPolling()
        let list = CursorPager<AppNotification>()
        await store.load(into: list)
        return (accounts, store, list)
    }

    @Test
    func aRefusedDeletionPutsTheNotificationsAndTheirCountBack() async throws {
        let (accounts, store, list) = try await Self.signedIn("refused-deletion-tests.invalid", deletionStatus: 500)
        let unread = try #require(list.items?.first)

        let deleteFailure = await store.delete(unread, from: list)
        #expect(deleteFailure != nil)
        #expect(list.items?.map(\.id) == ["unread", "read"])
        #expect(store.unreadCount == 1)

        let clearFailure = await store.clearAll(in: list)
        #expect(clearFailure != nil)
        #expect(list.items?.map(\.id) == ["unread", "read"])
        #expect(store.unreadCount == 1)
        withExtendedLifetime(accounts) {}
    }

    @Test
    func onlyDeletingAnUnreadNotificationLowersTheCount() async throws {
        let (accounts, store, list) = try await Self.signedIn("accepted-deletion-tests.invalid", deletionStatus: 200)
        let items = try #require(list.items)

        #expect(await store.delete(items[1], from: list) == nil)
        #expect(store.unreadCount == 1)
        #expect(await store.delete(items[0], from: list) == nil)
        #expect(store.unreadCount == 0)
        #expect(list.items?.isEmpty == true)
        withExtendedLifetime(accounts) {}
    }
}
