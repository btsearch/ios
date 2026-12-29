import Foundation

struct Operator: Decodable, Identifiable, Hashable, Sendable {
    struct Link: Decodable, Hashable, Sendable {
        let kind: String
        let operatorId: Int
    }

    struct Plmn: Decodable, Hashable, Sendable {
        let plmn: String
    }

    let id: Int
    let countryCode: String?
    let brandId: Int?
    let name: String
    let shortCode: String?
    let sortPriority: Int?
    let primaryPlmn: String?
    let conventions: OperatorConventions?
    let links: [Link]
    let plmns: [Plmn]?

    var isMain: Bool { sortPriority != nil }
    var shortLabel: String { shortCode ?? name }
    var sharedNetworkIDs: Set<Int> { Set(links.filter { $0.kind == "jvMember" }.map(\.operatorId)) }

    var allPlmns: Set<String> {
        Set((plmns ?? []).map(\.plmn) + [primaryPlmn].compactMap { $0 })
    }
}

struct Brand: Decodable, Identifiable, Hashable, Sendable {
    struct Logo: Decodable, Hashable, Sendable {
        let url: UploadLink
        let width: Double?
        let height: Double?
    }

    let id: Int
    let name: String
    let color: String?
    let logo: Logo?
}
