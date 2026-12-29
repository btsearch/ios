import Foundation
import Testing
@testable import towerbird

struct MapFiltersTests {
    @Test func turningIotOffClearsIotTypesAndDroppingNrClearsModes() {
        var filters = MapFilters()
        filters.iotOnly = true
        filters.iotTypes = [.redCap]
        filters.rats = [.nr, .lte]
        filters.nrModes = [.sa]

        filters.iotOnly = false
        filters.rats.remove(.nr)

        #expect(filters.iotTypes.isEmpty)
        #expect(filters.nrModes.isEmpty)
        #expect(filters.rats == [.lte])
    }

    @Test func keepingNrKeepsItsModes() {
        var filters = MapFilters()
        filters.rats = [.nr]
        filters.nrModes = [.sa]

        filters.rats.insert(.lte)

        #expect(filters.nrModes == [.sa])
    }

    @Test(arguments: [(45, 30), (31, 30), (30, 30), (1, 1), (0, 1), (-5, 1)])
    func recentDaysStayWithinTheSlider(typed: Int, used: Int) {
        var filters = MapFilters()
        filters.recentEnabled = true
        filters.recentDays = typed
        var expected = filters
        expected.recentDays = used

        #expect(filters.recentCutoff != nil)
        #expect(filters.recentCutoff == expected.recentCutoff)
    }

    @Test func recentCutoffIsLocalMidnightTheGivenDaysBack() throws {
        var filters = MapFilters()
        filters.recentEnabled = true
        filters.recentDays = 1

        let cutoff = try #require(filters.recentCutoff.flatMap(APIDate.parse))

        let calendar = Calendar.current
        #expect(cutoff == calendar.startOfDay(for: try #require(calendar.date(byAdding: .day, value: -1, to: .now))))
    }

    @Test func noCutoffIsSentWhileRecentIsOff() {
        var filters = MapFilters()
        filters.recentDays = 7

        #expect(filters.recentCutoff == nil)
        #expect(!filters.databaseQuery(bandIDs: []).contains { $0.name == "updatedAfter" || $0.name == "createdAfter" })
    }

    @Test func untickingEveryStatusSearchesThemAll() {
        var filters = MapFilters()
        filters.statuses = []

        let statuses = filters.databaseQuery(bandIDs: []).first { $0.name == "statuses" }?.value

        #expect(statuses == StationStatus.filterable.map(\.rawValue).joined(separator: ","))
        #expect(filters.activeCount(defaultStatuses: MapFilters.defaultStatuses) == 1)
    }

    @Test func theLastRecentFieldStaysTicked() {
        var filters = MapFilters()
        filters.toggleRecentField(.updated)
        #expect(filters.recentFields == [.updated])

        filters.toggleRecentField(.created)
        #expect(filters.recentFields == Set(MapFilters.RecentField.allCases))

        filters.toggleRecentField(.updated)
        #expect(filters.recentFields == [.created])
    }

    @Test(arguments: [false, true])
    func bandIDsStayWithinTheServersLimitOfAHundred(withUnknown: Bool) throws {
        let bands = (1...150).map { Band(id: $0, rat: .lte, code: "B\($0)", number: $0, name: "LTE 800", labelMhz: 800, duplex: "fdd", variant: nil) }
        var filters = MapFilters()
        filters.bandLabels = withUnknown ? [800, MapFilters.unknownBand] : [800]

        let ids = try #require(filters.bandIDs(from: bands))

        #expect(ids.count == 100)
        #expect(ids.first == "1")
        #expect((ids.last == "unknown") == withUnknown)
    }

    @Test func resettingKeepsTheSourceAndTheSearch() {
        var filters = MapFilters()
        filters.source = .register
        filters.query = "Katowice"
        filters.rats = [.lte]
        filters.operatorIDs = [1]
        filters.recentEnabled = true

        filters.reset(statuses: MapFilters.defaultStatuses)

        #expect(filters == MapFilters(source: .register, query: "Katowice"))
    }
}
