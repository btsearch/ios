import Testing
@testable import towerbird

struct MarkerRingTests {
    @Test func theRingShowsOnlyWhenEveryStationSharesTheStatus() {
        #expect(MarkerRing(statuses: [.awaitingCells, .awaitingCells]) == .awaitingCells)
        #expect(MarkerRing(statuses: [.inactive]) == .inactive)
        #expect(MarkerRing(statuses: [.inactive, .active]) == .standard)
        #expect(MarkerRing(statuses: []) == .standard)
    }

    @Test func activeOrUnknownStatusesKeepTheStandardRing() {
        #expect(MarkerRing(statuses: [.active, .active]) == .standard)
        #expect(MarkerRing(statuses: [nil]) == .standard)
        #expect(MarkerRing(statuses: [.inactive, nil]) == .standard)
    }
}
