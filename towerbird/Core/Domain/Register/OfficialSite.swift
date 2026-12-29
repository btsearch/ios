import CoreLocation
import Foundation

struct OfficialLocation: Decodable, Identifiable, Hashable, Sendable, AddressedPlace, Positioned {
    let id: Int
    let countryCode: String?
    let city: String?
    let address: String?
    let latitude: Double
    let longitude: Double
    var sites: [OfficialSite]?
    let regionId: Int?
    let region: Region?
    let precisionMeters: Int?
    let sourceRef: String?

    var regionCountryCode: String? { region?.countryCode ?? countryCode }
}

struct OfficialSite: Decodable, Identifiable, Hashable, Sendable {
    let id: Int
    let siteId: String?
    let operatorId: Int?
    let stationId: Int?
    let status: RegisterStatus?
    let permits: [Permit]?
    var location: OfficialLocation?
    let sourceKey: String?
    let sourceRef: String?
    let createdAt: Date?
    let updatedAt: Date?

    var code: String? { siteId?.nonBlankValue ?? sourceRef?.nonBlankValue }

    var isInService: Bool { status?.isInService != false }

    var isExpired: Bool {
        let permits = permits ?? []
        return !permits.isEmpty && permits.allSatisfy(\.isExpired)
    }

    // A permit sector without an azimuth has no known direction, unlike a station's
    var directions: Set<Azimuth> {
        Set((permits ?? []).flatMap { $0.sectors ?? [] }.compactMap(\.azimuth).map { Azimuth($0) }.filter(\.isValid))
    }

    func placed(at location: OfficialLocation) -> OfficialSite {
        var site = self
        site.location = location
        site.location?.sites = nil
        return site
    }
}

enum RegisterStatus: String, Hashable, Sendable, OpenEnum {
    case inService, approved, other

    var isInService: Bool { self != .approved }
}

enum PermitKind: String, Hashable, Sendable, OpenEnum {
    case permit, permitChange, registration, inventory, environmentalPermit, certificate, assessment, license, other

    var title: String? {
        switch self {
        case .permit: String(localized: "Permit")
        case .permitChange: String(localized: "Permit change")
        case .registration: String(localized: "Registration")
        case .inventory: String(localized: "Inventory")
        case .environmentalPermit: String(localized: "Environmental permit")
        case .certificate: String(localized: "Certificate")
        case .assessment: String(localized: "Assessment")
        case .license: String(localized: "License")
        case .other: nil
        }
    }
}

struct Permit: Decodable, Identifiable, Hashable, Sendable {
    struct Label: Decodable, Hashable, Sendable {
        let rat: Rat?
        let labelMhz: Int?
        let variant: String?
        let name: String?

        var isRailway: Bool { variant == "railway" }
    }

    struct PermitSector: Decodable, Hashable, Sendable {
        let azimuth: Int?
        let antennaHeightMeters: Double?
        let antennaType: String?

        var isIndoor: Bool { antennaType == "indoor" }
    }

    let id: Int
    let number: String?
    let kind: PermitKind?
    let expiresOn: String?
    let status: RegisterStatus?
    let createdAt: Date?
    let label: Label?
    let sectors: [PermitSector]?
    let datasets: [String]?

    var isInService: Bool { status?.isInService != false }

    var isExpired: Bool { APIDate.dayHasPassed(expiresOn) }

    var isNew: Bool { createdAt?.isRecent == true }

    var kindTitle: String {
        kind?.title ?? String(localized: "Record", comment: "A register entry of an unknown kind")
    }
}

struct OfficialSource: Decodable, Hashable, Sendable {
    struct Dataset: Decodable, Hashable, Sendable {
        let layer: String
    }

    let key: String
    let countryCode: String
    let shortName: String
    let datasets: [Dataset]
    let authority: String?
    let license: String?
    let homepageUrl: String?
    let attribution: String?
    let coverageNote: String?

    private enum CodingKeys: String, CodingKey {
        case key, countryCode, shortName, datasets, authority, license, homepageUrl, attribution, coverageNote
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        key = try container.decode(String.self, forKey: .key)
        countryCode = try container.decode(String.self, forKey: .countryCode)
        shortName = try container.decode(String.self, forKey: .shortName)
        datasets = try container.decode([Dataset].self, forKey: .datasets)
        authority = try container.decodeIfPresent(String.self, forKey: .authority)?.nonBlankValue
        license = try container.decodeIfPresent(String.self, forKey: .license)?.nonBlankValue
        homepageUrl = try container.decodeIfPresent(String.self, forKey: .homepageUrl)?.nonBlankValue
        attribution = try container.decodeIfPresent(String.self, forKey: .attribution)?.nonBlankValue
        coverageNote = try container.decodeIfPresent(String.self, forKey: .coverageNote)?.nonBlankValue
    }

    var publishesSites: Bool { datasets.contains { $0.layer == "sites" } }
}

struct OfficialBandLabel: Decodable, Hashable, Sendable {
    let countryCode: String
    let labelMhz: Int?
}
