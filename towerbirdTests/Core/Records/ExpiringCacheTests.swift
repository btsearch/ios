import Foundation
import Testing
@testable import towerbird

@MainActor
struct ExpiringCacheTests {
    private actor Source {
        private(set) var fetches = 0
        private var waiting: [CheckedContinuation<Int, Error>] = []

        var isAsked: Bool { !waiting.isEmpty }

        func fetch() async throws -> Int {
            fetches += 1
            return try await withCheckedThrowingContinuation { waiting.append($0) }
        }

        func answer(_ result: Result<Int, Error>) {
            let callers = waiting
            waiting = []
            for caller in callers { caller.resume(with: result) }
        }
    }

    private static func cache(_ source: Source, lifetime: TimeInterval = 60) -> ExpiringCache<String, Int> {
        ExpiringCache(lifetime: lifetime) { _ in try await source.fetch() }
    }

    private static func untilAsked(_ source: Source) async throws {
        var tries = 0
        while !(await source.isAsked), tries < 400 {
            tries += 1
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(await source.isAsked)
    }

    @Test
    func callersAskingTogetherShareOneRequest() async throws {
        let source = Source()
        let cache = Self.cache(source)
        let first = Task { try await cache.value(for: "PL") }
        let second = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        await Task.yield()
        await source.answer(.success(7))

        #expect(try await first.value == 7)
        #expect(try await second.value == 7)
        #expect(await source.fetches == 1)
        #expect(cache.cachedValue(for: "PL") == 7)
    }

    @Test
    func aCancelledCallerLeavesTheRequestForTheNextCaller() async throws {
        let source = Source()
        let cache = Self.cache(source)
        let abandoned = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        abandoned.cancel()

        let next = Task { try await cache.value(for: "PL") }
        await Task.yield()
        await source.answer(.success(7))

        #expect(try await next.value == 7)
        await #expect(throws: CancellationError.self) { try await abandoned.value }
        #expect(await source.fetches == 1)
    }

    @Test
    func aResultNobodyWaitedForIsKeptFromWhenItArrived() async throws {
        let source = Source()
        let cache = Self.cache(source, lifetime: 0.5)
        let abandoned = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        abandoned.cancel()
        await source.answer(.success(7))
        _ = await abandoned.result

        #expect(cache.cachedValue(for: "PL") == 7)
        #expect(try await cache.value(for: "PL") == 7)
        #expect(await source.fetches == 1)

        try await Task.sleep(for: .milliseconds(600))
        #expect(cache.cachedValue(for: "PL") == nil)
        let again = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        await source.answer(.success(8))
        #expect(try await again.value == 8)
        #expect(await source.fetches == 2)
    }

    @Test
    func aFailedRequestIsTriedAgain() async throws {
        let source = Source()
        let cache = Self.cache(source)
        let failing = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        await source.answer(.failure(URLError(.notConnectedToInternet)))
        await #expect(throws: URLError.self) { try await failing.value }
        #expect(cache.cachedValue(for: "PL") == nil)

        let retried = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)
        await source.answer(.success(3))
        #expect(try await retried.value == 3)
        #expect(await source.fetches == 2)
    }

    @Test
    func aResultArrivingAfterRemoveAnswersItsCallerButIsNotKept() async throws {
        let source = Source()
        let cache = Self.cache(source)
        let caller = Task { try await cache.value(for: "PL") }
        try await Self.untilAsked(source)

        cache.remove("PL")
        await source.answer(.success(7))

        #expect(try await caller.value == 7)
        #expect(cache.cachedValue(for: "PL") == nil)
    }

    @Test
    func aStoredValueIsServedUntilRemoved() async throws {
        let source = Source()
        let cache = Self.cache(source)
        cache.store(5, for: "PL")
        cache.store(6, for: "DE")
        #expect(try await cache.value(for: "PL") == 5)
        #expect(await source.fetches == 0)
        cache.remove("PL")
        #expect(cache.cachedValue(for: "PL") == nil)
        #expect(cache.cachedValue(for: "DE") == 6)
        cache.removeAll()
        #expect(cache.cachedValue(for: "DE") == nil)
    }
}
