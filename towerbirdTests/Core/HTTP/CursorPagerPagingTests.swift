import Foundation
import Testing
@testable import towerbird

@MainActor
struct CursorPagerPagingTests {
    private struct Row: Decodable, Identifiable, Sendable {
        let id: String
    }

    @MainActor
    private final class Feed {
        var pages: [String?: (ids: [String], next: String?)] = [:]
        private(set) var cursors: [String?] = []

        func fetch(_ cursor: String?) throws -> Page<Row> {
            cursors.append(cursor)
            let (ids, next) = pages[cursor] ?? ([], nil)
            return CursorPagerPagingTests.page(ids, next: next)
        }
    }

    @MainActor
    private final class HeldPage {
        private var continuation: CheckedContinuation<Page<Row>, Never>?

        var isAsked: Bool { continuation != nil }

        func fetch() async -> Page<Row> {
            await withCheckedContinuation { continuation = $0 }
        }

        func answer(_ ids: [String], next: String? = nil) {
            continuation?.resume(returning: CursorPagerPagingTests.page(ids, next: next))
            continuation = nil
        }
    }

    private static func page(_ ids: [String], next: String? = nil) -> Page<Row> {
        Page(data: ids.map(Row.init), paging: Paging(limit: nil, nextCursor: next, total: nil))
    }

    @Test func pagesAppendWithoutDuplicatesUntilTheCursorRunsOut() async {
        let feed = Feed()
        feed.pages[nil] = (["a", "b"], "c2")
        feed.pages["c2"] = (["b", "c"], nil)
        let pager = CursorPager<Row>()

        await pager.load { try feed.fetch($0) }
        #expect(pager.items?.map(\.id) == ["a", "b"])
        #expect(pager.cursor == "c2")

        await pager.loadMore()
        #expect(pager.items?.map(\.id) == ["a", "b", "c"], "a page repeating a row doesn't duplicate it")
        #expect(pager.cursor == nil)
        #expect(feed.cursors == [nil, "c2"])

        await pager.loadMore()
        #expect(feed.cursors.count == 2, "no request after the end")
    }

    @Test func aSlowFirstPageDoesNotReplaceTheOneAskedForAfterIt() async throws {
        let slow = HeldPage()
        let pager = CursorPager<Row>()
        let overtaken = Task { await pager.load { _ in await slow.fetch() } }
        try await waitUntil { slow.isAsked }

        await pager.load { _ in Self.page(["new"]) }
        slow.answer(["old"])

        #expect(await overtaken.value == false)
        #expect(pager.items?.map(\.id) == ["new"])
    }

    @Test func aNextPageArrivingAfterTheRowsWereReplacedIsIgnored() async throws {
        let late = HeldPage()
        let pager = CursorPager<Row>()
        await pager.load { cursor in
            if cursor == nil { return Self.page(["a"], next: "a2") }
            return await late.fetch()
        }
        let other = CursorPager<Row>()
        await other.load { _ in Self.page(["x"], next: "x2") }

        let nextPage = Task { await pager.loadMore() }
        try await waitUntil { late.isAsked }
        pager.adopt(other)
        #expect(!pager.isLoadingMore)
        late.answer(["b"], next: "a3")
        await nextPage.value

        #expect(pager.items?.map(\.id) == ["x"])
        #expect(pager.cursor == "x2")
        #expect(!pager.hasLoadedMore)
    }
}
