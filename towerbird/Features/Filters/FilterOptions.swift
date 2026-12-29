import Foundation

@MainActor
struct FilterOptions {
    struct OperatorGroup {
        let countryCode: String
        let inline: [Operator]
        let more: [Operator]
        let isOffScreen: Bool

        func title(among count: Int) -> String? {
            if isOffScreen {
                return String(localized: "\(Country.flag(for: countryCode)) \(Country.name(for: countryCode)), off screen", comment: "Section header: a country's flag and name, for operators picked in a country not on screen")
            }
            return count > 1 ? Country.flaggedName(for: countryCode) : nil
        }
    }

    let catalog: Catalog
    let countriesOnMap: [String]
    let filters: MapFilters
    let source: MapFilters.Source
    var registerBandLabels: [OfficialBandLabel]?

    private static let inlineMinorOperators = 5

    var countries: [String] {
        let inView = countriesOnMap.isEmpty ? catalog.countries.map(\.code) : countriesOnMap
        let picked = filters.countryCodes
        guard !picked.isEmpty else { return inView }
        let allowed = inView.filter(picked.contains)
        return allowed.isEmpty ? picked.sorted() : allowed
    }

    var showsCountryFacet: Bool {
        countriesOnMap.count > 1 || !filters.countryCodes.isEmpty
    }

    var countryFacet: [String] {
        countriesOnMap + filters.countryCodes.subtracting(countriesOnMap).sorted()
    }

    var bandLabels: [Int] {
        let offered: [Int]
        if source == .register, let registerBandLabels {
            let countries = countries
            offered = registerBandLabels.filter { countries.contains($0.countryCode) }.compactMap(\.labelMhz).filter { $0 > 0 }
        } else {
            offered = catalog.bandLabels(for: countries)
        }
        return Set(offered).union(filters.bandLabels.filter { $0 != MapFilters.unknownBand }).sorted()
    }

    var operatorGroups: [OperatorGroup] {
        var result: [OperatorGroup] = []
        for code in countries {
            if !source.coversEveryCountry, catalog.country(code)?.hasRegister != true { continue }
            if let group = Self.operatorGroup(in: code, catalog: catalog) { result.append(group) }
        }
        guard source.coversEveryCountry else { return result }
        let shown = Set(result.map(\.countryCode))
        var offScreen: [String: [Operator]] = [:]
        for op in catalog.operators where filters.operatorIDs.contains(op.id) {
            guard let code = op.countryCode, !shown.contains(code) else { continue }
            offScreen[code, default: []].append(op)
        }
        let offScreenGroups = offScreen
            .map { OperatorGroup(countryCode: $0.key, inline: $0.value, more: [], isOffScreen: true) }
            .sorted { Country.precedes($0.countryCode, $1.countryCode) }
        return result + offScreenGroups
    }

    static func operatorGroup(in code: String, catalog: Catalog) -> OperatorGroup? {
        let groups = catalog.operators(in: code)
        if !groups.main.isEmpty {
            return OperatorGroup(countryCode: code, inline: groups.main, more: groups.minor, isOffScreen: false)
        }
        guard !groups.minor.isEmpty else { return nil }
        let inline = Array(groups.minor.prefix(inlineMinorOperators))
        return OperatorGroup(countryCode: code, inline: inline, more: Array(groups.minor.dropFirst(inlineMinorOperators)), isOffScreen: false)
    }

    nonisolated static func bandTitle(_ label: Int) -> String {
        if label == MapFilters.unknownBand { return String(localized: "Unknown band", comment: "A band whose frequency isn't known") }
        return Band.frequencyTitle(mhz: label)
    }
}
