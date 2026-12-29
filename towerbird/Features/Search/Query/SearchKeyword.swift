import Foundation

enum SearchSurface: Hashable, Sendable {
    case map, stations
}

struct SearchKeyword: Identifiable, Sendable {
    enum Category: CaseIterable, Hashable, Sendable {
        case common, location, cell, gsm, umts, lte, nr, identifiers, date

        var title: String {
            switch self {
            case .common: String(localized: "Common", comment: "A group of search filters")
            case .location: String(localized: "Location", comment: "A group of search filters")
            case .cell: String(localized: "Cells", comment: "A group of search filters")
            case .gsm: "GSM"
            case .umts: "UMTS"
            case .lte: "LTE"
            case .nr: "5G NR"
            case .identifiers: String(localized: "Other Identifiers", comment: "A group of search filters")
            case .date: String(localized: "Dates", comment: "A group of search filters")
            }
        }
    }

    enum ValueKind: Hashable, Sendable {
        case choice, boolean, plmn, country, region, band, date, gps, number, text
    }

    struct Choice: Hashable, Sendable {
        let value: String
        var label: String?
        var tag: String?
        var aliases: [String] = []
    }

    let key: String
    let summary: LocalizedStringResource
    let category: Category
    let surfaces: Set<SearchSurface>
    let kind: ValueKind
    var choices: [Choice] = []
    var example: String?

    var id: String { key }
    var name: String { String(key.dropLast()) }
    var isMultiValue: Bool { ![.boolean, .date, .gps].contains(kind) }
    var acceptsTypedValue: Bool { [.gps, .number, .text, .date].contains(kind) }
    var needsCatalog: Bool { [.plmn, .country, .region, .band].contains(kind) }

    var hint: LocalizedStringResource? {
        switch kind {
        case .number: "Decimal or hexadecimal number (0x1A2B). Separate several values with commas."
        case .text: "Part of the text is enough. Separate several values with commas."
        case .gps: "Latitude and longitude, separated by a comma."
        default: nil
        }
    }

    var hintExample: String? {
        switch kind {
        case .number: "125432, 0x1EA58"
        case .gps: "52.2297,21.0122"
        case .text: example
        default: nil
        }
    }

    func accepts(_ value: String) -> Bool {
        let folded = value.lowercased()
        switch kind {
        case .boolean:
            return Self.booleanValues.contains(folded)
        case .choice:
            return choices.contains { $0.value.lowercased() == folded || $0.aliases.contains(folded) }
        default:
            return true
        }
    }

    static func named(_ name: String) -> SearchKeyword? {
        byName[name.lowercased()]
    }

    static func available(on surface: SearchSurface) -> [SearchKeyword] {
        surface == .map ? mapKeywords : stationsKeywords
    }

    static func frequent(on surface: SearchSurface) -> [SearchKeyword] {
        let offered = available(on: surface)
        return Array(frequentKeys.compactMap { key in offered.first { $0.key == key } }.prefix(6))
    }

    private static let frequentKeys = ["rat:", "band:", "plmn:", "status:", "city:", "region:", "has_photo:", "uplink:"]
    private static let booleanValues: Set<String> = ["true", "false", "1", "0", "yes", "no", "on", "off", "y", "n", "enabled", "disabled"]

    // The server also parses mnc, the app just doesn't offer it
    static let serverNames = all.map(\.name) + ["mnc"]

    private static let both: Set<SearchSurface> = [.map, .stations]

    private static let ratChoices = Rat.known.reversed().map { Choice(value: $0.name, tag: $0.generation) }
    private static let statusChoices = [
        Choice(value: "published", label: StationStatus.active.title, aliases: ["active"]),
        Choice(value: "pending", label: StationStatus.awaitingCells.title, aliases: ["awaitingcells"]),
        Choice(value: "inactive", label: StationStatus.inactive.title)
    ]
    private static let backhaulChoices = BackhaulMedium.allCases.map { medium in
        Choice(value: medium.rawValue, label: medium.title, aliases: medium == .xdsl ? ["dsl"] : [])
    }
    private static let duplexChoices = [
        Choice(value: "FDD"),
        Choice(value: "TDD"),
        Choice(value: "null", label: String(localized: "Unknown"), aliases: ["false"])
    ]
    private static let nrModeChoices = [Choice(value: "SA"), Choice(value: "NSA")]
    private static let iotChoices = [Choice(value: "LTE", tag: "NB-IoT/LTE-M"), Choice(value: "NR", tag: "RedCap")]
    private static let cellTypeChoices = CellType.known.map { type in
        Choice(value: type.rawValue, label: type.title, aliases: [type.rawValue + "cell"])
    }
    private static let structureChoices = StructureType.all.map { type in
        Choice(value: type.rawValue, label: type.title)
    } + [Choice(value: "unknown", label: String(localized: "Without a structure"))]

    static let all: [SearchKeyword] = [
        SearchKeyword(key: "bts_id:", summary: "Station ID", category: .common, surfaces: both, kind: .text),
        SearchKeyword(key: "plmn:", summary: "Any of the operator's PLMNs (5 or 6 digits)", category: .common, surfaces: [.map], kind: .plmn, example: "26001"),
        SearchKeyword(key: "city:", summary: "City name", category: .common, surfaces: both, kind: .text, example: "Kraków"),
        SearchKeyword(key: "address:", summary: "Address", category: .common, surfaces: both, kind: .text),
        SearchKeyword(key: "rat:", summary: "Technology (GSM, UMTS, LTE, NR)", category: .common, surfaces: [.map], kind: .choice, choices: ratChoices, example: "LTE, NR"),
        SearchKeyword(key: "band:", summary: "Band in MHz (e.g. 800, 1800, 2100)", category: .common, surfaces: [.map], kind: .band, example: "800, 1800"),
        SearchKeyword(key: "status:", summary: "Station status (published, pending, inactive)", category: .common, surfaces: [.stations], kind: .choice, choices: statusChoices, example: "published"),
        SearchKeyword(key: "has_photo:", summary: "Has a photo (true, false)", category: .common, surfaces: both, kind: .boolean, example: "true"),
        SearchKeyword(key: "has_azimuth:", summary: "Has an azimuth (true, false)", category: .common, surfaces: both, kind: .boolean),
        SearchKeyword(key: "uplink:", summary: "Backhaul type (fiber, microwave, satellite, xdsl)", category: .common, surfaces: both, kind: .choice, choices: backhaulChoices, example: "fiber"),
        SearchKeyword(key: "gps:", summary: "GPS coordinates (latitude, longitude)", category: .location, surfaces: both, kind: .gps),
        SearchKeyword(key: "country:", summary: "Two-letter country code (ISO 3166-1)", category: .location, surfaces: [.map], kind: .country),
        SearchKeyword(key: "region:", summary: "Region code (e.g. MAZ, SL, WP)", category: .location, surfaces: [.map], kind: .region, example: "MAZ, SL"),
        SearchKeyword(key: "structure_type:", summary: "Structure type", category: .location, surfaces: [.map], kind: .choice, choices: structureChoices),
        SearchKeyword(key: "structure_note:", summary: "Structure note", category: .location, surfaces: both, kind: .text),
        SearchKeyword(key: "duplex:", summary: "Band duplex (FDD, TDD, null for unknown)", category: .cell, surfaces: both, kind: .choice, choices: duplexChoices),
        SearchKeyword(key: "is_confirmed:", summary: "Confirmed cell (true, false)", category: .cell, surfaces: both, kind: .boolean),
        SearchKeyword(key: "cell_notes:", summary: "Cell notes", category: .cell, surfaces: both, kind: .text),
        SearchKeyword(key: "cell_type:", summary: "Cell type (macro, micro, pico, femto)", category: .cell, surfaces: both, kind: .choice, choices: cellTypeChoices),
        SearchKeyword(key: "iot_rat:", summary: "IoT technology (LTE, NR)", category: .cell, surfaces: [.map], kind: .choice, choices: iotChoices),
        SearchKeyword(key: "lac:", summary: "LAC in GSM", category: .gsm, surfaces: both, kind: .number),
        SearchKeyword(key: "cid:", summary: "CID of a GSM cell", category: .gsm, surfaces: both, kind: .number),
        SearchKeyword(key: "rnc:", summary: "RNC in UMTS", category: .umts, surfaces: both, kind: .number),
        SearchKeyword(key: "umts_cid:", summary: "CID of a UMTS cell", category: .umts, surfaces: both, kind: .number),
        SearchKeyword(key: "cid_long:", summary: "Long CID of a UMTS cell", category: .umts, surfaces: both, kind: .number),
        SearchKeyword(key: "umts_lac:", summary: "LAC in UMTS", category: .umts, surfaces: both, kind: .number),
        SearchKeyword(key: "uarfcn:", summary: "UARFCN of a UMTS cell", category: .umts, surfaces: both, kind: .number),
        SearchKeyword(key: "enbid:", summary: "eNBID of an LTE station", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "ecid:", summary: "ECI of an LTE cell", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "lte_clid:", summary: "CLID of an LTE cell", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "tac:", summary: "TAC in LTE", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "lte_pci:", summary: "PCI of an LTE cell", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "earfcn:", summary: "EARFCN of an LTE cell", category: .lte, surfaces: both, kind: .number),
        SearchKeyword(key: "gnbid:", summary: "gNBID of a 5G station", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "nci:", summary: "NCI of a 5G cell", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "nr_clid:", summary: "CLID of a 5G cell", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "nrtac:", summary: "TAC in 5G", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "nr_pci:", summary: "PCI of a 5G cell", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "arfcn:", summary: "ARFCN of a 5G cell", category: .nr, surfaces: both, kind: .number),
        SearchKeyword(key: "nr_mode:", summary: "5G NR mode (SA, NSA)", category: .nr, surfaces: [.map], kind: .choice, choices: nrModeChoices),
        SearchKeyword(key: "networks_id:", summary: "NetWorks ID", category: .identifiers, surfaces: both, kind: .text),
        SearchKeyword(key: "networks_name:", summary: "NetWorks name", category: .identifiers, surfaces: both, kind: .text),
        SearchKeyword(key: "mno_name:", summary: "MNO name", category: .identifiers, surfaces: both, kind: .text),
        SearchKeyword(key: "created_after:", summary: "Created after (YYYY-MM-DD)", category: .date, surfaces: both, kind: .date),
        SearchKeyword(key: "created_before:", summary: "Created before (YYYY-MM-DD)", category: .date, surfaces: both, kind: .date),
        SearchKeyword(key: "updated_after:", summary: "Updated after (YYYY-MM-DD)", category: .date, surfaces: both, kind: .date),
        SearchKeyword(key: "updated_before:", summary: "Updated before (YYYY-MM-DD)", category: .date, surfaces: both, kind: .date)
    ]

    private static let mapKeywords = all.filter { $0.surfaces.contains(.map) }
    private static let stationsKeywords = all.filter { $0.surfaces.contains(.stations) }
    private static let byName = Dictionary(all.map { ($0.name, $0) }, uniquingKeysWith: { first, _ in first })
}

extension SearchKeyword: Hashable {
    static func == (lhs: SearchKeyword, rhs: SearchKeyword) -> Bool { lhs.key == rhs.key }
    func hash(into hasher: inout Hasher) { hasher.combine(key) }
}
