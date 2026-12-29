import Foundation

struct EditConventions: Equatable {
    static let defaultGnbidLength = 24

    var sharedAreaCode: CountryConventions.SharedAreaCode?
    var gnbidLength: Int
    var lteSectorRule: OperatorConventions.LteSectorRule?
    var earfcnByBandCode: [String: Int]
    var identifierKinds: Set<StationIdentifierKind>
    var features: Country.Features?
    var primaryPlmn: String?
    var operatorCountryCode: String?
    var operatorShortLabel: String?
    var allowsCellNetworks: Bool
    var allowsHostStations: Bool
    var allowsOwnerProposals: Bool

    init(country: Country?, operator info: Operator?) {
        let conventions = info?.conventions
        primaryPlmn = info?.primaryPlmn
        operatorCountryCode = info?.countryCode
        operatorShortLabel = info?.shortLabel
        sharedAreaCode = country?.conventions?.sharedAreaCode
        gnbidLength = conventions?.gnbidLength ?? country?.conventions?.defaultGnbidLength ?? Self.defaultGnbidLength
        lteSectorRule = conventions?.lteSectorRule
        earfcnByBandCode = Dictionary((conventions?.defaultEarfcns ?? []).map { ($0.bandCode, $0.earfcn) }) { first, _ in first }
        identifierKinds = Set((conventions?.identifierKinds ?? []).compactMap(StationIdentifierKind.init(rawValue:)))
        features = country?.features
        allowsCellNetworks = country?.capabilities?.cellNetworks != false
        allowsHostStations = country?.capabilities?.editableHostStations == true
        allowsOwnerProposals = country?.features?.structureOwnerProposals == true
    }

    func sharesAreaCode(_ rat: Rat) -> Bool {
        switch rat {
        case .gsm: true
        case .umts: sharedAreaCode?.umts ?? true
        case .lte: sharedAreaCode?.lte ?? true
        case .nr: sharedAreaCode?.nr ?? true
        case .cdma, .iot, .other: false
        }
    }
}
