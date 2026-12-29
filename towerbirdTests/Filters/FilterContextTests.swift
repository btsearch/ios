import SwiftUI
import Testing
@testable import towerbird

@MainActor
struct FilterContextTests {
    private final class Held<Value>: @unchecked Sendable {
        var value: Value

        init(_ value: Value) {
            self.value = value
        }

        var binding: Binding<Value> {
            Binding(get: { self.value }, set: { self.value = $0 })
        }
    }

    private let filters = Held(MapFilters())
    private let licensees = Held<Set<Int>>([7])

    private func context(defaultStatuses: Set<StationStatus> = MapFilters.defaultStatuses, offersLicensees: Bool = true) -> FilterContext {
        FilterContext(
            filters: filters.binding,
            source: .database,
            defaultStatuses: defaultStatuses,
            countriesOnMap: [],
            licensees: FilterContext.Licensees(isOffered: offersLicensees, all: { [] }, selection: licensees.binding, load: {})
        )
    }

    @Test func pickedLicenseesCountOnlyWhileTheirLayerIsOn() {
        #expect(context(offersLicensees: true).activeCount == 1)
        #expect(context(offersLicensees: false).activeCount == 0)
    }

    @Test func resettingClearsLicenseesTheLayerHides() {
        context(offersLicensees: false).reset()

        #expect(licensees.value.isEmpty)
    }

    @Test func eachSurfaceCountsStatusesAgainstItsOwnDefault() {
        licensees.value = []
        filters.value.statuses = StationsModel.defaultStatuses

        #expect(context(defaultStatuses: StationsModel.defaultStatuses).activeCount == 0)
        #expect(context(defaultStatuses: MapFilters.defaultStatuses).activeCount == 1)
    }
}
