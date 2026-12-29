import Foundation
import Observation

@MainActor
@Observable
final class AreaLoader<Query: Hashable, Answer> {
    typealias Areas = AreaCache<Query, Answer>

    struct Fetched {
        let answer: Answer
        let rows: Int
        let total: Int?
    }

    private(set) var shown: Areas.Loaded?
    private(set) var isLoading = false
    private(set) var error: Error?

    @ObservationIgnored var onShow: ((Areas.Loaded) -> Void)?
    @ObservationIgnored var onFail: ((Error) -> Void)?
    @ObservationIgnored private var areas: Areas
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var loadingKey: Areas.Key?
    @ObservationIgnored private var lastRequest: (visible: BBox, query: Query, zoom: Double?)?
    @ObservationIgnored private let grid: (BBox) -> BBox
    @ObservationIgnored private let limit: (Query) -> Int
    @ObservationIgnored private let serves: (_ loaded: Query, _ wanted: Query) -> Bool
    @ObservationIgnored private let fetch: @MainActor (BBox, Query) async throws -> Fetched

    init(
        lifetime: TimeInterval = AreaCacheDefaults.lifetime,
        capacity: Int = AreaCacheDefaults.capacity,
        grid: @escaping (BBox) -> BBox = { $0.snapped(divisions: 4, margin: 0.2) },
        limit: @escaping (Query) -> Int,
        serves: @escaping (_ loaded: Query, _ wanted: Query) -> Bool = { $0 == $1 },
        fetch: @escaping @MainActor (BBox, Query) async throws -> Fetched
    ) {
        areas = Areas(lifetime: lifetime, capacity: capacity)
        self.grid = grid
        self.limit = limit
        self.serves = serves
        self.fetch = fetch
    }

    var isRefused: Bool { (error as? APIError)?.isUnauthorized == true }

    func load(_ visible: BBox, query: Query, zoom: Double? = nil, after delay: Duration, force: Bool = false) {
        lastRequest = (visible, query, zoom)
        if !force, areas.shownCovers(visible, zoom: zoom, where: { serves($0, query) }) {
            cancel()
            return
        }
        let key = Areas.Key(box: grid(visible), query: query)
        guard force || key != loadingKey else { return }
        task?.cancel()
        loadingKey = key
        task = Task { [weak self] in
            if delay > .zero {
                try? await Task.sleep(for: delay)
                guard !Task.isCancelled else { return }
            }
            await self?.fetchAndShow(key, zoom: zoom)
        }
    }

    func reload() {
        guard let lastRequest else { return }
        areas.forgetRecent()
        areas.shown = nil
        load(lastRequest.visible, query: lastRequest.query, zoom: lastRequest.zoom, after: .zero, force: true)
    }

    func forget(where shouldForget: (Query) -> Bool = { _ in true }) {
        areas.forgetRecent(where: shouldForget)
        if let shown = areas.shown, shouldForget(shown.key.query) { areas.shown = nil }
    }

    func trim() {
        areas.forgetRecent()
    }

    func cancel() {
        task?.cancel()
        task = nil
        loadingKey = nil
        if isLoading { isLoading = false }
        if error != nil { error = nil }
    }

    func clear() {
        cancel()
        lastRequest = nil
        areas.shown = nil
        if shown != nil { shown = nil }
    }

    private func fetchAndShow(_ key: Areas.Key, zoom: Double?) async {
        defer { if loadingKey == key, !Task.isCancelled { loadingKey = nil } }
        if let cached = areas.recentAnswer(for: key) {
            show(cached)
            return
        }
        isLoading = true
        do {
            let fetched = try await fetch(key.box, key.query)
            guard !Task.isCancelled else { return }
            let loaded = Areas.Loaded(key: key, answer: fetched.answer, rows: fetched.rows, total: fetched.total, limit: limit(key.query), zoom: zoom)
            areas.remember(loaded)
            show(loaded)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            isLoading = false
            self.error = error
            onFail?(error)
        }
    }

    private func show(_ loaded: Areas.Loaded) {
        areas.shown = loaded
        isLoading = false
        error = nil
        shown = loaded
        onShow?(loaded)
    }
}
