import Foundation
import Testing
@testable import towerbird

struct MapFiltersQueryTests {
    private static let bands = [
        Band(id: 5, rat: .lte, code: nil, number: 20, name: "LTE 800", labelMhz: 800, duplex: "fdd", variant: nil),
        Band(id: 3, rat: .lte, code: "B20", number: 20, name: "LTE 800", labelMhz: 800, duplex: "fdd", variant: nil),
        Band(id: 9, rat: .lte, code: "B3", number: 3, name: "LTE 1800", labelMhz: 1800, duplex: "fdd", variant: nil),
    ]

    private static func pairs(_ items: [URLQueryItem]) -> [String] {
        items.map { "\($0.name)=\($0.value ?? "")" }
    }

    private static func cutoff(daysAgo days: Int) throws -> String {
        let calendar = Calendar.current
        return APIDate.string(calendar.startOfDay(for: try #require(calendar.date(byAdding: .day, value: -days, to: .now))))
    }

    @Test
    func databaseBuildsEveryFilterInOrder() throws {
        var filters = MapFilters()
        filters.countryCodes = ["PL", "DE"]
        filters.operatorIDs = [3, 1]
        filters.rats = [.gsm, .nr]
        filters.nrModes = [.nsa]
        filters.iotOnly = true
        filters.bandLabels = [800]
        filters.statuses = [.inactive, .active]
        filters.backhaul = [.xdsl, .fiber]
        filters.recentEnabled = true
        filters.recentDays = 7
        filters.recentFields = [.created]

        let bandIDs = try #require(filters.bandIDs(from: Self.bands))
        let cutoff = try Self.cutoff(daysAgo: 7)
        #expect(Self.pairs(filters.databaseQuery(bandIDs: bandIDs)) == [
            "statuses=active,inactive",
            "countryCodes=DE,PL",
            "operatorIds=1,3",
            "keepOtherCountries=true",
            "rats=nr,gsm",
            "nrModes=nsa",
            "iotRats=nr,lte",
            "bandIds=3,5",
            "backhaulMediums=fiber,xdsl",
            "createdAfter=\(cutoff)",
        ])
    }

    @Test
    func defaultFiltersSendOnlyActiveStations() {
        #expect(Self.pairs(MapFilters().databaseQuery(bandIDs: [])) == ["statuses=active"])
    }

    @Test
    func chosenIotTypesNarrowTheIotRats() {
        var filters = MapFilters()
        filters.iotOnly = true
        filters.iotTypes = [.lteIot]
        #expect(Self.pairs(filters.databaseQuery(bandIDs: [])).contains("iotRats=lte"))
        filters.iotOnly = false
        #expect(!Self.pairs(filters.databaseQuery(bandIDs: [])).contains { $0.hasPrefix("iotRats") })
    }

    @Test
    func registerIgnoresDatabaseOnlyFilters() {
        var filters = MapFilters()
        filters.countryCodes = ["PL"]
        filters.rats = [.lte]
        filters.iotOnly = true
        filters.bandLabels = [MapFilters.unknownBand, 1800, 800]
        filters.statuses = [.inactive]
        filters.backhaul = [.fiber]
        #expect(Self.pairs(filters.registerQuery()) == ["rats=lte,iot", "bandLabels=800,1800"])
    }

    @Test
    func createdAndUpdatedTogetherSendUpdatedAfterToTheDatabaseAndChangedAfterToTheRegister() throws {
        var both = MapFilters()
        both.recentEnabled = true
        both.recentDays = 1
        both.recentFields = Set(MapFilters.RecentField.allCases)
        let cutoff = try Self.cutoff(daysAgo: 1)
        #expect(Self.pairs(both.databaseQuery(bandIDs: [])).filter { $0.contains("After=") } == ["updatedAfter=\(cutoff)"])
        #expect(Self.pairs(both.registerQuery()) == ["changedAfter=\(cutoff)"])

        var created = both
        created.recentFields = [.created]
        #expect(Self.pairs(created.registerQuery()) == ["createdAfter=\(cutoff)"])
        var updated = both
        updated.recentFields = [.updated]
        #expect(Self.pairs(updated.registerQuery()) == ["updatedAfter=\(cutoff)"])
    }

    @Test
    func bandIdsWaitForTheCatalogAndMatchNothingWhenNoBandFits() {
        var filters = MapFilters()
        #expect(filters.bandIDs(from: []) == [])
        filters.bandLabels = [800]
        #expect(filters.bandIDs(from: []) == nil)
        filters.bandLabels = [2600]
        #expect(filters.bandIDs(from: Self.bands) == ["2147483647"])
        filters.bandLabels = [MapFilters.unknownBand]
        #expect(filters.bandIDs(from: Self.bands) == ["unknown"])
    }

    @Test
    func activeFiltersAreCounted() {
        var filters = MapFilters()
        #expect(filters.activeCount(defaultStatuses: MapFilters.defaultStatuses) == 0)
        filters.rats = [.nr]
        filters.nrModes = [.sa]
        filters.statuses = [.inactive]
        #expect(filters.activeCount(defaultStatuses: MapFilters.defaultStatuses) == 3)
        filters.source = .register
        #expect(filters.activeCount(defaultStatuses: MapFilters.defaultStatuses) == 3, "the register can't filter by mode")
    }
}
