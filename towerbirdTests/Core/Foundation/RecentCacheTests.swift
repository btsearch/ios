import Testing
@testable import towerbird

struct RecentCacheTests {
    private typealias Cache = RecentCache<BBox, Set<String>>

    private static func box(_ index: Int) -> BBox {
        BBox(west: Double(index), south: 50, east: Double(index) + 1, north: 51)
    }

    @Test func aFullCacheDropsOnlyItsOldestEntry() {
        var cache = Cache(lifetime: 300, capacity: 3)
        for index in 0..<4 {
            cache.remember(["PL"], for: Self.box(index))
        }

        #expect(cache.value(for: Self.box(0)) == nil)
        #expect(cache.value(for: Self.box(1)) == ["PL"])
        #expect(cache.value(for: Self.box(3)) == ["PL"])
    }

    @Test func rememberingAnEntryAgainMakesItTheNewest() {
        var cache = Cache(lifetime: 300, capacity: 2)
        cache.remember(["PL"], for: Self.box(0))
        cache.remember(["DE"], for: Self.box(1))
        cache.remember(["CZ"], for: Self.box(0))
        cache.remember(["SK"], for: Self.box(2))

        #expect(cache.value(for: Self.box(0)) == ["CZ"])
        #expect(cache.value(for: Self.box(1)) == nil)
    }

    @Test func theNewestMatchWins() {
        var cache = Cache(lifetime: 300, capacity: 8)
        let wide = BBox(west: 14, south: 49, east: 24, north: 55)
        let wider = BBox(west: 13, south: 48, east: 25, north: 56)
        let inside = BBox(west: 20, south: 52, east: 21, north: 53)
        cache.remember(["PL"], for: wide)
        cache.remember(["PL", "DE"], for: wider)

        #expect(cache.newest { box, _ in box.contains(inside) } == ["PL", "DE"])
        #expect(cache.newest { $0.contains(inside) && $1.count <= 1 } == ["PL"])
    }

    @Test func anEntryPastItsLifetimeIsGone() {
        var cache = Cache(lifetime: 0, capacity: 8)
        cache.remember(["PL"], for: Self.box(0))

        #expect(cache.value(for: Self.box(0)) == nil)
        #expect(cache.newest { _, _ in true } == nil)
    }

    @Test func forgettingDropsOnlyTheMatchingKeys() {
        var cache = Cache(lifetime: 300, capacity: 8)
        cache.remember(["PL"], for: Self.box(0))
        cache.remember(["DE"], for: Self.box(1))

        cache.forget { $0 == Self.box(0) }
        #expect(cache.value(for: Self.box(0)) == nil)
        #expect(cache.value(for: Self.box(1)) == ["DE"])

        cache.forget()
        #expect(cache.value(for: Self.box(1)) == nil)
    }
}
