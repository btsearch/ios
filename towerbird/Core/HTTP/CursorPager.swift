import Foundation
import Observation

@MainActor
@Observable
final class CursorPager<Item: Decodable & Identifiable & Sendable> {
    typealias Fetch = @MainActor (_ cursor: String?) async throws -> Page<Item>

    private enum NextPage {
        case idle, loading, failed
    }

    struct Snapshot {
        fileprivate let items: [Item]?
        fileprivate let cursor: String?
        fileprivate let total: Int?
        fileprivate let hasLoadedMore: Bool
    }

    private(set) var items: [Item]?
    private(set) var cursor: String?
    private(set) var total: Int?
    private(set) var errorMessage: String?
    private(set) var hasLoadedMore = false
    private var nextPage = NextPage.idle

    @ObservationIgnored private var fetch: Fetch?
    @ObservationIgnored private var rowsGeneration = 0
    @ObservationIgnored private var firstPageGeneration = 0

    var state: LoadState<[Item]> {
        if let items { return .loaded(items) }
        if let errorMessage { return .failed(errorMessage) }
        return .loading
    }

    var isLoadingMore: Bool { nextPage == .loading }

    var loadMoreFailed: Bool { nextPage == .failed }

    var snapshot: Snapshot {
        Snapshot(items: items, cursor: cursor, total: total, hasLoadedMore: hasLoadedMore)
    }

    @discardableResult
    func load(_ fetch: @escaping Fetch) async -> Bool {
        firstPageGeneration += 1
        let request = firstPageGeneration
        do {
            let page = try await fetch(nil)
            guard request == firstPageGeneration else { return false }
            replaceRows()
            self.fetch = fetch
            items = page.data
            cursor = page.paging?.nextCursor
            total = page.paging?.total
            errorMessage = nil
            return true
        } catch {
            guard request == firstPageGeneration, !(error is CancellationError) else { return false }
            errorMessage = error.localizedDescription
            return false
        }
    }

    func loadMore() async {
        guard let fetch, let cursor, !isLoadingMore else { return }
        let generation = rowsGeneration
        nextPage = .loading
        do {
            let page = try await fetch(cursor)
            guard generation == rowsGeneration else { return }
            nextPage = .idle
            let known = Set((items ?? []).map(\.id))
            items = (items ?? []) + page.data.filter { !known.contains($0.id) }
            self.cursor = page.paging?.nextCursor
            total = page.paging?.total ?? total
            hasLoadedMore = true
        } catch {
            guard generation == rowsGeneration else { return }
            nextPage = Task.isCancelled ? .idle : .failed
        }
    }

    func reset() {
        firstPageGeneration += 1
        replaceRows()
        fetch = nil
        items = nil
        cursor = nil
        total = nil
        errorMessage = nil
    }

    func adopt(_ other: CursorPager) {
        firstPageGeneration += 1
        replaceRows()
        fetch = other.fetch
        items = other.items
        cursor = other.cursor
        total = other.total
        hasLoadedMore = other.hasLoadedMore
        errorMessage = nil
    }

    func update(_ id: Item.ID, _ change: (inout Item) -> Void) {
        guard var rows = items, let index = rows.firstIndex(where: { $0.id == id }) else { return }
        change(&rows[index])
        items = rows
    }

    func updateAll(_ change: (inout Item) -> Void) {
        guard var rows = items else { return }
        for index in rows.indices { change(&rows[index]) }
        items = rows
    }

    func remove(_ id: Item.ID) {
        items?.removeAll { $0.id == id }
    }

    func clear() {
        replaceRows()
        items = []
        cursor = nil
    }

    func restore(_ snapshot: Snapshot) {
        items = snapshot.items
        cursor = snapshot.cursor
        total = snapshot.total
        hasLoadedMore = snapshot.hasLoadedMore
    }

    private func replaceRows() {
        rowsGeneration += 1
        nextPage = .idle
        hasLoadedMore = false
    }
}
