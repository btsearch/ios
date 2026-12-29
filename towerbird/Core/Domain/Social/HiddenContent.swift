import Foundation

struct BlockedUser: Decodable, Identifiable, Hashable, Sendable {
    let user: UserRef
    let blockedAt: Date

    var id: UserRef.ID { user.id }
}

struct HiddenContent: Decodable, Identifiable, Hashable, Sendable {
    enum Kind: String, Hashable, Sendable, OpenEnum {
        case comment, list, other
    }

    struct ID: Hashable, Sendable {
        let kind: Kind
        let targetID: String
    }

    let targetType: Kind
    let targetId: String
    let excerpt: String?
    let station: StationRef?
    let hiddenAt: Date

    var id: ID { ID(kind: targetType, targetID: targetId) }
}
