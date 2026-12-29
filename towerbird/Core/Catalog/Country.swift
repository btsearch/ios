import Foundation

struct Country: Decodable, Identifiable, Hashable, Sendable {
    struct Capabilities: Decodable, Hashable, Sendable {
        struct TerrainProfiles: Decodable, Hashable, Sendable {
            let receiverBounds: BBox?
        }

        let official: Bool?
        let microwaveLinks: Bool?
        let emf: Bool?
        let terrainProfiles: TerrainProfiles?
        let cellNetworks: Bool?
        let editableHostStations: Bool?
    }

    struct Features: Decodable, Hashable, Sendable {
        let psc: Bool?
        let bsic: Bool?
        let structureOwnerProposals: Bool?
        let observationsPublic: Bool?
    }

    let code: String
    let isVisible: Bool?
    let contributions: String?
    let features: Features?
    let capabilities: Capabilities?
    let conventions: CountryConventions?
    let defaultView: BBox?

    var id: String { code }
    var name: String { Self.name(for: code) }
    var flag: String { Self.flag(for: code) }
    var hasRegister: Bool { capabilities?.official == true }
    var hasMicrowaveLinks: Bool { capabilities?.microwaveLinks == true }
    var hasEMFReports: Bool { capabilities?.emf == true }
    var acceptsSubmissions: Bool { contributions == "open" }
    var sharesObservations: Bool { features?.observationsPublic != false }

    static func name(for code: String) -> String {
        Locale.current.localizedString(forRegionCode: code) ?? code
    }

    static func precedes(_ lhs: String, _ rhs: String) -> Bool {
        name(for: lhs).localizedStandardCompare(name(for: rhs)) == .orderedAscending
    }

    private static let regionalIndicatorOffset: UInt32 = 0x1F1E6 - 0x41

    static func flag(for code: String) -> String {
        String(String.UnicodeScalarView(code.uppercased().unicodeScalars.compactMap { UnicodeScalar(regionalIndicatorOffset + $0.value) }))
    }

    static func flaggedName(for code: String) -> String {
        "\(flag(for: code)) \(name(for: code))"
    }
}

struct Region: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let countryCode: String?
    let code: String?
    let name: String
}
