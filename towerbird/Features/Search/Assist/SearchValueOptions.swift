import Foundation

struct SearchValueOption: Identifiable, Hashable {
    let value: String
    let label: String
    var code: String?
    var tags: [String] = []
    var brand: OperatorBrand?
    var countryCode: String?
    var groupCountryCode: String?

    // Two operators in a country can share a PLMN
    var id: String { "\(groupCountryCode ?? ""):\(value):\(label)" }
}

@MainActor
enum SearchValueOptions {
    static func options(for keyword: SearchKeyword, catalog: Catalog) -> [SearchValueOption] {
        switch keyword.kind {
        case .choice:
            return keyword.choices.map { choice in
                SearchValueOption(
                    value: choice.value,
                    label: choice.label ?? choice.value,
                    code: choice.label == nil ? nil : choice.value,
                    tags: choice.tag.map { tag in [tag] } ?? []
                )
            }
        case .boolean:
            return [
                SearchValueOption(value: "true", label: String(localized: "Yes"), code: "true"),
                SearchValueOption(value: "false", label: String(localized: "No"), code: "false")
            ]
        case .plmn:
            return operators(in: catalog)
        case .country:
            return catalog.countries.map { country in
                SearchValueOption(value: country.code, label: country.name, code: country.code, countryCode: country.code)
            }
        case .region:
            return regions(in: catalog)
        case .band:
            return bands(in: catalog)
        case .date:
            return datePresets()
        case .gps, .number, .text:
            return []
        }
    }

    static func filtered(_ options: [SearchValueOption], by typed: String) -> [SearchValueOption] {
        let wanted = TextFolding.fold(typed.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !wanted.isEmpty else { return options }
        return options.filter { TextFolding.fold($0.label).contains(wanted) || TextFolding.fold($0.value).contains(wanted) }
    }

    private static let bandRats = Array(Rat.known.reversed())

    private static func operators(in catalog: Catalog) -> [SearchValueOption] {
        let listed = catalog.countries.map(\.code)
        let unlisted = Set(catalog.operators.compactMap(\.countryCode)).subtracting(listed).sorted()
        return (listed + unlisted).flatMap { code -> [SearchValueOption] in
            let groups = catalog.operators(in: code)
            return (groups.main + groups.minor).compactMap { info in
                info.primaryPlmn.map { plmn in
                    SearchValueOption(value: plmn, label: info.name, code: plmn, brand: catalog.brand(forOperatorID: info.id), groupCountryCode: code)
                }
            }
        }
    }

    private static func regions(in catalog: Catalog) -> [SearchValueOption] {
        catalog.regions.enumerated()
            .sorted { ($0.element.countryCode ?? "", $0.offset) < ($1.element.countryCode ?? "", $1.offset) }
            .compactMap { entry in
                entry.element.code.map { code in
                    SearchValueOption(value: code, label: entry.element.name, code: code, groupCountryCode: entry.element.countryCode)
                }
            }
    }

    private static func bands(in catalog: Catalog) -> [SearchValueOption] {
        var ratsByLabel: [Int: Set<Rat>] = [:]
        for band in catalog.bands {
            guard let label = band.labelMhz, label > 0 else { continue }
            ratsByLabel[label, default: []].insert(band.rat)
        }
        return ratsByLabel.keys.sorted().map { label -> SearchValueOption in
            let rats = ratsByLabel[label] ?? []
            return SearchValueOption(value: String(label), label: Band.frequencyTitle(mhz: label), code: Band.isGigahertz(label) ? String(label) : nil, tags: bandRats.filter(rats.contains).map(\.name))
        }
    }

    private static func datePresets() -> [SearchValueOption] {
        let today = Date.now
        let calendar = Calendar.current
        let presets: [(label: String, days: Int)] = [
            (String(localized: "Today"), 0),
            (String(localized: "7 days ago"), 7),
            (String(localized: "30 days ago"), 30)
        ]
        var options = presets.map { preset -> SearchValueOption in
            let day = APIDate.dayString(calendar.date(byAdding: .day, value: -preset.days, to: today) ?? today)
            return SearchValueOption(value: day, label: preset.label, code: day)
        }
        let yearStart = APIDate.dayString(calendar.dateInterval(of: .year, for: today)?.start ?? today)
        options.append(SearchValueOption(value: yearStart, label: String(localized: "Start of the year"), code: yearStart))
        return options
    }
}
