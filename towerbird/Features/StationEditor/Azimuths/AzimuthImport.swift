import CoreLocation
import Foundation

enum AzimuthSource {
    case emf
    case register(OfficialSource)
    case partner(Operator)

    var title: String {
        switch self {
        case .emf: String(localized: "EMF Report")
        case let .register(source): source.shortName
        case let .partner(partner): String(localized: "\(partner.shortLabel) Station")
        }
    }

    var fetchTitle: String {
        switch self {
        case .emf: String(localized: "Fetch Azimuths from the EMF Report")
        case let .register(source): String(localized: "Fetch Azimuths from \(source.shortName)")
        case let .partner(partner): String(localized: "Fetch Azimuths from the \(partner.shortLabel) Station")
        }
    }

    var hint: String {
        switch self {
        case .emf: String(localized: "The latest report at these coordinates")
        case .register: String(localized: "Azimuths from this station's permits")
        case .partner: String(localized: "The partner's station at the same location")
        }
    }

    var notFoundMessage: String {
        switch self {
        case .emf: String(localized: "No azimuths in the latest EMF report.")
        case let .register(source): String(localized: "No azimuths from \(source.shortName) for this station and operator.")
        case .partner: String(localized: "No azimuths found at the partner's station.")
        }
    }

    var failedMessage: String {
        switch self {
        case .emf: String(localized: "Couldn't fetch azimuths from the latest EMF report.")
        case let .register(source): String(localized: "Couldn't fetch azimuths from \(source.shortName).")
        case .partner: String(localized: "Couldn't copy the azimuths.")
        }
    }
}

struct FetchedAzimuths {
    let degrees: [Int]
    let title: String
    var subtitle: String?
}

@MainActor
struct AzimuthImport {
    let draft: StationDraft
    let catalog: Catalog

    var sources: [AzimuthSource] {
        var sources: [AzimuthSource] = offersEMF ? [.emf] : []
        sources += registerSources.map(AzimuthSource.register)
        if draft.station != nil, let partner = catalog.partner(ofOperatorID: draft.operatorID) { sources.append(.partner(partner)) }
        return sources
    }

    func fetch(from source: AzimuthSource, service: TowerbirdService, sibling: @MainActor () async throws -> Station?) async throws -> FetchedAzimuths? {
        switch source {
        case .emf:
            guard let siteID, let point = emfPoint else { return nil }
            let report = try await service.emfAntennas(siteID: siteID, latitude: point.latitude, longitude: point.longitude)
            let azimuths = report.antennas.map(\.azimuth)
            let sectorAntennas = azimuths.count(where: { $0 != nil && $0 != Double(Sector.omnidirectional) })
            return FetchedAzimuths(
                degrees: Self.sectorDegrees(azimuths).sorted(),
                title: String(localized: "Azimuths from the EMF Report"),
                subtitle: Self.reportLine(measuredOn: report.report?.measuredOn, sectorAntennas: sectorAntennas)
            )
        case let .register(official):
            guard let siteID, let operatorID = draft.operatorID else { return nil }
            let permits = try await service.officialPermits(siteID: siteID, operatorID: operatorID, sourceKey: official.key)
            let azimuths = permits.flatMap { ($0.sectors ?? []).map { $0.azimuth.map { Double($0) } } }
            return FetchedAzimuths(degrees: Self.sectorDegrees(azimuths).sorted(), title: String(localized: "Azimuths from \(official.shortName) Permits"))
        case let .partner(partner):
            guard let sibling = try await sibling() else { return nil }
            let name = catalog.operatorInfo(sibling.operatorId)?.shortLabel ?? partner.shortLabel
            let degrees = Self.sectorDegrees((sibling.sectors ?? []).map { Double($0.azimuth ?? Sector.omnidirectional) })
            return FetchedAzimuths(degrees: degrees, title: String(localized: "Azimuths from the \(name) Station"))
        }
    }

    private var siteID: String? { draft.siteID.nonBlankValue }

    private var emfPoint: CLLocationCoordinate2D? { draft.station?.location?.coordinate ?? draft.place.point.coordinate }

    private var countryCode: String? { catalog.countryCode(of: draft.subject) }

    private var country: Country? { catalog.country(countryCode) }

    private var offersEMF: Bool {
        siteID != nil && emfPoint != nil && country?.capabilities?.emf == true
    }

    private var registerSources: [OfficialSource] {
        guard siteID != nil, draft.operatorID != nil, country?.hasRegister == true else { return [] }
        return (catalog.officialSources ?? []).filter { $0.publishesSites && $0.countryCode == countryCode }
    }

    // 360 stays omnidirectional instead of wrapping to 0
    static func sectorDegrees(_ azimuths: [Double?]) -> [Int] {
        azimuths.compactMap { azimuth -> Int? in
            guard let azimuth, azimuth.isFinite, (0...Double(Sector.omnidirectional)).contains(azimuth) else { return nil }
            return Azimuth(azimuth).degrees ?? Sector.omnidirectional
        }
        .uniqued()
    }

    private static func reportLine(measuredOn: String?, sectorAntennas: Int) -> String {
        let report = APIDate.day(measuredOn).map { String(localized: "Report of \($0.formatted(date: .long, time: .omitted))") }
            ?? String(localized: "Latest report")
        return String(localized: "\(report), \(sectorAntennas) sector antennas")
    }
}
