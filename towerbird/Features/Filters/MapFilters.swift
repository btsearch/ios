import Foundation

struct MapFilters: Hashable, Sendable {
    enum Source: String, CaseIterable, Hashable, Sendable, Identifiable {
        case database, register
        var id: String { rawValue }

        func title(registerName: String) -> String {
            self == .database ? String(localized: "Database") : registerName
        }

        // The register's search only matches plain text
        var takesSearchQuery: Bool { self == .database }
        var filtersByStationDetails: Bool { self == .database }
        var coversEveryCountry: Bool { self == .database }
    }

    enum RecentField: String, CaseIterable, Hashable, Sendable, Identifiable {
        case updated, created
        var id: String { rawValue }
        var title: String {
            self == .updated
                ? String(localized: "Updated", comment: "Filter option: the date a station was last changed")
                : String(localized: "Created", comment: "Filter option: the date a station was added")
        }
    }

    // Sent as `iotRats`, with the RAT the IoT cell belongs to
    enum IotType: String, CaseIterable, Hashable, Sendable, Identifiable {
        case redCap = "nr"
        case lteIot = "lte"
        var id: String { rawValue }
        var title: String { self == .redCap ? "RedCap" : "NB-IoT/LTE-M" }
    }

    static let unknownBand = 0
    static let defaultStatuses: Set<StationStatus> = [.active]
    static let recentDaysRange = 1...30
    private static let noMatchBandID = "2147483647"
    private static let bandIDLimit = 100

    var source: Source = .database
    var countryCodes: Set<String> = []
    var operatorIDs: Set<Int> = []
    var rats: Set<Rat> = [] {
        didSet { if !rats.contains(.nr) { nrModes = [] } }
    }
    var iotOnly = false {
        didSet { if !iotOnly { iotTypes = [] } }
    }
    var nrModes: Set<NRMode> = []
    var iotTypes: Set<IotType> = []
    var bandLabels: Set<Int> = []
    var statuses = MapFilters.defaultStatuses
    var backhaul: Set<BackhaulMedium> = []
    var recentEnabled = false
    var recentDays = 30
    var recentFields: Set<RecentField> = [.updated]
    var query = ""

    func activeCount(defaultStatuses: Set<StationStatus>) -> Int {
        var count = 0
        if source != .database { count += 1 }
        if !countryCodes.isEmpty { count += 1 }
        if !operatorIDs.isEmpty { count += 1 }
        if !rats.isEmpty { count += 1 }
        if iotOnly { count += 1 }
        if source.filtersByStationDetails, !nrModes.isEmpty { count += 1 }
        if source.filtersByStationDetails, !iotTypes.isEmpty { count += 1 }
        if !bandLabels.isEmpty { count += 1 }
        if statuses != defaultStatuses { count += 1 }
        if !backhaul.isEmpty { count += 1 }
        if recentEnabled { count += 1 }
        return count
    }

    mutating func toggleRecentField(_ field: RecentField) {
        var fields = recentFields
        fields.toggle(field)
        if !fields.isEmpty { recentFields = fields }
    }

    mutating func reset(statuses: Set<StationStatus>) {
        self = MapFilters(source: source, statuses: statuses, query: query)
    }

    var recentCutoff: String? {
        guard recentEnabled else { return nil }
        let calendar = Calendar.current
        let days = min(max(recentDays, Self.recentDaysRange.lowerBound), Self.recentDaysRange.upperBound)
        let start = calendar.startOfDay(for: calendar.date(byAdding: .day, value: -days, to: .now) ?? .now)
        return APIDate.string(start)
    }

    func bandIDs(from bands: [Band]) -> [String]? {
        guard !bandLabels.isEmpty else { return [] }
        guard !bands.isEmpty else { return nil }
        let asksForUnknown = bandLabels.contains(Self.unknownBand)
        var ids = bands
            .filter { band in band.labelMhz.map { $0 > 0 && bandLabels.contains($0) } ?? false }
            .sorted { lhs, rhs in
                if (lhs.code != nil) != (rhs.code != nil) { return lhs.code != nil }
                return lhs.id < rhs.id
            }
            .prefix(Self.bandIDLimit - (asksForUnknown ? 1 : 0))
            .map { String($0.id) }
        if asksForUnknown { ids.append("unknown") }
        return ids.isEmpty ? [Self.noMatchBandID] : ids
    }

    func databaseQuery(bandIDs: [String]) -> [URLQueryItem] {
        var query: [URLQueryItem] = []
        let statusList = statuses.isEmpty ? StationStatus.filterable : StationStatus.filterable.filter(statuses.contains)
        query.add("statuses", list: statusList.map(\.rawValue))
        query.add("countryCodes", list: countryCodes.sorted())
        if !operatorIDs.isEmpty {
            query.add("operatorIds", list: operatorIDs.sorted())
            query.add("keepOtherCountries", "true")
        }
        query.add("rats", list: Rat.known.filter(rats.contains).map(\.rawValue))
        query.add("nrModes", list: NRMode.filterable.filter(nrModes.contains).map(\.rawValue))
        if iotOnly {
            let types = iotTypes.isEmpty ? IotType.allCases : IotType.allCases.filter(iotTypes.contains)
            query.add("iotRats", list: types.map(\.rawValue))
        }
        if !bandLabels.isEmpty { query.add("bandIds", list: bandIDs) }
        query.add("backhaulMediums", list: BackhaulMedium.allCases.filter(backhaul.contains).map(\.rawValue))
        // Creating also sets updatedAt, so updatedAfter covers both
        query.add(recentFields.contains(.updated) ? "updatedAfter" : "createdAfter", recentCutoff)
        return query
    }

    var searchText: String { query.apiSearchText }

    func registerQuery() -> [URLQueryItem] {
        var query: [URLQueryItem] = []
        if !operatorIDs.isEmpty {
            query.add("operatorIds", list: operatorIDs.sorted())
            query.add("keepOtherCountries", "true")
        }
        var registerRats = Rat.known.filter(rats.contains).map(\.rawValue)
        if iotOnly { registerRats.append("iot") }
        query.add("rats", list: registerRats)
        query.add("bandLabels", list: bandLabels.filter { $0 != Self.unknownBand }.sorted())
        query.add(registerRecentParameter, recentCutoff)
        return query
    }

    // Register imports can leave updatedAt before createdAt, so both need changedAfter
    private var registerRecentParameter: String {
        if recentFields.count > 1 { return "changedAfter" }
        return recentFields.contains(.created) ? "createdAfter" : "updatedAfter"
    }
}
