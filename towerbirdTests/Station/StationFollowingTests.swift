import Foundation
import Synchronization
import Testing
@testable import towerbird

@MainActor
struct StationFollowingTests {
    private final class Backend: Sendable {
        private let answers: [Bool]
        private let held: Int?
        private let refusesChanges: Bool
        private let count = Mutex(0)
        private let released = DispatchSemaphore(value: 0)

        init(answers: [Bool], held: Int? = nil, refusesChanges: Bool = false) {
            self.answers = answers
            self.held = held
            self.refusesChanges = refusesChanges
        }

        var asked: Int { count.withLock { $0 } }

        func release() { released.signal() }

        func answer(_ request: URLRequest) -> StubURLProtocol.Answer? {
            guard request.url?.lastPathComponent == "watch" else { return nil }
            guard request.httpMethod == "GET" else { return refusesChanges ? (500, "{}") : (200, "{}") }
            let index = count.withLock { count in
                count += 1
                return count - 1
            }
            if index == held { released.wait() }
            return (200, #"{"data":{"isWatched":\#(answers[index])}}"#)
        }
    }

    private let following = StationFollowing(target: .database(1862))

    private static func signedIn(_ host: String, _ backend: Backend) async throws -> SwitchingAccounts {
        let accounts = try SwitchingAccounts(host) { request, _ in backend.answer(request) }
        await accounts.signIn(as: "a")
        return accounts
    }

    @Test func aRefusedChangeGoesBackToWhatTheServerHas() async throws {
        let accounts = try await Self.signedIn("following-refused-tests.invalid", Backend(answers: [true], refusesChanges: true))
        await following.load(service: accounts.service, account: "a")

        await #expect(throws: APIError.self) { try await following.toggleWatch(service: accounts.service) }

        #expect(following.watch == .known(isWatched: true))
    }

    @Test func aLateAnswerForThePreviousAccountIsIgnored() async throws {
        let backend = Backend(answers: [true, false], held: 0)
        let accounts = try await Self.signedIn("following-account-tests.invalid", backend)
        let late = Task { await following.load(service: accounts.service, account: "a") }
        try await waitUntil { backend.asked == 1 }

        await following.load(service: accounts.service, account: "b")
        backend.release()
        await late.value

        #expect(following.watch == .known(isWatched: false))
    }

    @Test func aLateAnswerDoesNotUndoANewerChange() async throws {
        let backend = Backend(answers: [false, false, false], held: 0)
        let accounts = try await Self.signedIn("following-change-tests.invalid", backend)
        let late = Task { await following.load(service: accounts.service, account: "a") }
        try await waitUntil { backend.asked == 1 }
        await following.load(service: accounts.service, account: "b")
        await following.load(service: accounts.service, account: "a")

        try await following.toggleWatch(service: accounts.service)
        backend.release()
        await late.value

        #expect(following.watch == .known(isWatched: true))
    }

    @Test func aCancelledRefreshKeepsWhatWasKnown() async throws {
        let backend = Backend(answers: [true, false], held: 1)
        let accounts = try await Self.signedIn("following-cancel-tests.invalid", backend)
        await following.load(service: accounts.service, account: "a")
        let refreshing = Task { await following.refresh(service: accounts.service, signedIn: true) }
        try await waitUntil { backend.asked == 2 }

        refreshing.cancel()
        await refreshing.value
        backend.release()

        #expect(following.watch == .known(isWatched: true))
    }
}
