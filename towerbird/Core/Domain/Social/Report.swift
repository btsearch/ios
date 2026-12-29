import Foundation

enum ReportTarget: Hashable, Sendable {
    case comment(Comment.ID)
    case photo(Photo.ID)
    case user(UserRef.ID)

    var type: String {
        switch self {
        case .comment: "comment"
        case .photo: "photo"
        case .user: "user"
        }
    }

    var id: String {
        switch self {
        case let .comment(id), let .photo(id), let .user(id): id
        }
    }
}

struct ReportSubject: Hashable, Identifiable, Sendable {
    let target: ReportTarget
    let author: UserRef?

    var id: ReportTarget { target }
}

enum ReportReason: String, CaseIterable, Identifiable, Encodable, Sendable {
    case spam, harassment, hate, explicit, illegal, privacy, other

    var id: Self { self }
}
