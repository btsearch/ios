import Foundation

struct UserRef: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let username: String?
    let name: String?
    let image: UploadLink?

    var shownName: String? { name?.nonBlankValue }
    var shownUsername: String? { username?.nonBlankValue }
    var displayName: String { shownName ?? shownUsername ?? Self.deletedAccountName }
    var handle: String { shownUsername.map { "@\($0)" } ?? displayName }
    static var deletedAccountName: String { String(localized: "Deleted account") }
    var avatarURL: URL? { image?.url }
}

// Someone else's private profile has only the photo, username and join date
struct UserProfile: Decodable, Hashable, Sendable {
    struct Contact: Decodable, Hashable, Sendable {
        let instagram: String?
        let facebook: String?
        let email: String?

        var isEmpty: Bool { [instagram, facebook, email].allSatisfy { ($0 ?? "").isEmpty } }
    }

    struct CommentSummary: Decodable, Hashable, Sendable {
        struct OperatorCount: Decodable, Hashable, Sendable {
            let operatorId: Int?
            let count: Int
        }

        let total: Int
        let operatorCounts: [OperatorCount]?
    }

    let id: String
    let username: String?
    let image: UploadLink?
    let createdAt: Date?
    let name: String?
    let bio: String?
    let role: String?
    let visibility: String?
    let isRestricted: Bool?
    let isBlocked: Bool?
    let contact: Contact?
    let isContactHidden: Bool?
    let hunterRegionIds: [Int]?
    let comments: CommentSummary?
    let photoCount: Int?

    var avatarURL: URL? { image?.url }
    var isPrivate: Bool { visibility == "private" }
    var ref: UserRef { UserRef(id: id, username: username, name: name, image: image) }
}

struct Me: Decodable, Hashable, Sendable {
    struct Limits: Decodable, Hashable, Sendable {
        let lists: Int?
    }

    let id: String
    let username: String?
    let name: String?
    let image: UploadLink?
    let role: String?
    let limits: Limits?

    var avatarURL: URL? { image?.url }
}
