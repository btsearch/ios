import Foundation
import Testing
@testable import towerbird

struct AreaCacheTests {
    private typealias Cache = AreaCache<String, [Int]>

    private static let city = BBox(west: 19.0, south: 50.2, east: 19.1, north: 50.3)
    private static let street = BBox(west: 19.04, south: 50.24, east: 19.06, north: 50.26)

    private static func loaded(_ box: BBox, query: String = "pins", rows: Int, total: Int?, limit: Int = 1500, zoom: Double? = nil) -> Cache.Loaded {
        Cache.Loaded(key: Cache.Key(box: box, query: query), answer: Array(0..<rows), rows: rows, total: total, limit: limit, zoom: zoom)
    }

    @Test
    func anAnswerPastItsLifetimeIsNotServed() async throws {
        var cache = Cache(lifetime: 0.2)
        cache.remember(Self.loaded(Self.city, rows: 3, total: 3))
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "pins")) != nil)
        try await Task.sleep(for: .milliseconds(300))
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "pins")) == nil)
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.street, query: "pins")) == nil)
    }

    @Test
    func aZoomInsideACompleteAnswerIsServedFromIt() {
        var cache = Cache()
        cache.remember(Self.loaded(Self.city, rows: 3, total: 3))
        let zoomed = cache.recentAnswer(for: Cache.Key(box: Self.street, query: "pins"))
        #expect(zoomed?.key.box == Self.city)
        #expect(zoomed?.answer == [0, 1, 2])
    }

    @Test
    func aZoomInsideATruncatedAnswerAsksTheServer() {
        var cache = Cache()
        cache.remember(Self.loaded(Self.city, rows: 1500, total: 4000))
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.street, query: "pins")) == nil)
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "pins")) != nil, "the same box is still its own answer")
    }

    @Test
    func aCompleteAnswerServesOnlyItsOwnQueryAndBoxesInsideIt() {
        var cache = Cache()
        cache.remember(Self.loaded(Self.street, rows: 3, total: 3))
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.street, query: "links")) == nil)
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "pins")) == nil)
    }

    @Test
    func theNewestCoveringAnswerWins() {
        var cache = Cache()
        cache.remember(Self.loaded(Self.city, rows: 1, total: 1))
        cache.remember(Self.loaded(BBox(west: 18.9, south: 50.1, east: 19.2, north: 50.4), rows: 2, total: 2))
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.street, query: "pins"))?.answer == [0, 1])
    }

    @Test
    func anAnswerIsCompleteWhenItHoldsEveryRow() {
        #expect(Self.loaded(Self.city, rows: 10, total: 10).isComplete)
        #expect(!Self.loaded(Self.city, rows: 10, total: 11).isComplete)
        #expect(Self.loaded(Self.city, rows: 10, total: nil).isComplete, "fewer rows than the limit")
        #expect(!Self.loaded(Self.city, rows: 1500, total: nil).isComplete, "as many rows as the limit")
    }

    @Test
    func theShownAnswerCoversAViewInsideIt() {
        var cache = Cache()
        cache.shown = Self.loaded(Self.city, rows: 3, total: 3)
        #expect(cache.shownCovers(Self.street) { $0 == "pins" })
        #expect(!cache.shownCovers(Self.street) { $0 == "links" })
        #expect(!cache.shownCovers(BBox(west: 18.9, south: 50.2, east: 19.1, north: 50.3)) { _ in true })
    }

    @Test
    func aTruncatedShownAnswerCoversOnlyAboutTheSameZoom() {
        var cache = Cache()
        cache.shown = Self.loaded(Self.city, rows: 1500, total: 4000, zoom: 12)
        #expect(cache.shownCovers(Self.street, zoom: 12.4) { _ in true })
        #expect(!cache.shownCovers(Self.street, zoom: 13) { _ in true })
        #expect(!cache.shownCovers(Self.street) { _ in true })
    }

    @Test(arguments: [1e-9, -1e-9, 3e-9, -3e-9, 5e-9])
    func cameraJitterNeitherRestartsNorRepeatsTheLoad(nudge: Double) {
        let offGrid = BBox(west: 19.0123, south: 50.2077, east: 19.0981, north: 50.2933)
        var cache = Cache()
        cache.shown = Self.loaded(offGrid.snapped(divisions: 4, margin: 0.2), rows: 1, total: 1)
        let jittered = BBox(west: offGrid.west + nudge, south: offGrid.south + nudge, east: offGrid.east + nudge, north: offGrid.north + nudge)

        #expect(jittered.snapped(divisions: 4, margin: 0.2) == offGrid.snapped(divisions: 4, margin: 0.2))
        #expect(cache.shownCovers(jittered) { $0 == "pins" })
    }

    @Test
    func forgettingDropsOnlyTheMatchingQueries() {
        var cache = Cache()
        cache.remember(Self.loaded(Self.city, query: "pins", rows: 1, total: 1))
        cache.remember(Self.loaded(Self.city, query: "links", rows: 1, total: 1))
        cache.forgetRecent { $0 == "pins" }
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "pins")) == nil)
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "links")) != nil)
        cache.forgetRecent()
        #expect(cache.recentAnswer(for: Cache.Key(box: Self.city, query: "links")) == nil)
    }
}
