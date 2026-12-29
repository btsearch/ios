import Foundation

enum AreaCacheDefaults {
    static let lifetime: TimeInterval = 120
    static let capacity = 16
}

struct AreaCache<Query: Hashable, Answer> {
    struct Key: Hashable {
        let box: BBox
        let query: Query
    }

    struct Loaded {
        let key: Key
        let answer: Answer
        let rows: Int
        let total: Int?
        let isComplete: Bool
        let zoom: Double?
        let date = Date()

        init(key: Key, answer: Answer, rows: Int, total: Int?, limit: Int, zoom: Double? = nil) {
            self.key = key
            self.answer = answer
            self.rows = rows
            self.total = total
            self.zoom = zoom
            isComplete = total.map { $0 <= rows } ?? (rows < limit)
        }
    }

    var shown: Loaded?
    private var recent: RecentCache<Key, Loaded>
    private let lifetime: TimeInterval

    private static var cappedZoomSlack: Double { 0.5 }

    init(lifetime: TimeInterval = AreaCacheDefaults.lifetime, capacity: Int = AreaCacheDefaults.capacity) {
        self.lifetime = lifetime
        recent = RecentCache(lifetime: lifetime, capacity: capacity)
    }

    func shownCovers(_ visible: BBox, zoom: Double? = nil, where matches: (Query) -> Bool) -> Bool {
        guard let shown, matches(shown.key.query), shown.key.box.contains(visible) else { return false }
        if shown.isComplete { return true }
        guard let zoom, let shownZoom = shown.zoom, Date().timeIntervalSince(shown.date) < lifetime else { return false }
        return abs(zoom - shownZoom) < Self.cappedZoomSlack
    }

    func recentAnswer(for key: Key) -> Loaded? {
        recent.value(for: key) ?? recent.newest { _, loaded in
            loaded.isComplete && loaded.key.query == key.query && loaded.key.box.contains(key.box)
        }
    }

    mutating func remember(_ loaded: Loaded) {
        recent.remember(loaded, for: loaded.key)
    }

    mutating func forgetRecent(where shouldForget: (Query) -> Bool = { _ in true }) {
        recent.forget { shouldForget($0.query) }
    }
}
