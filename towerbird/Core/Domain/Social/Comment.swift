import Foundation

struct Comment: Decodable, Identifiable, Hashable, Sendable {
    struct Attachment: Decodable, Hashable, Sendable {
        let id: String
        let url: UploadLink
    }

    struct Mention: Decodable, Hashable, Sendable {
        let username: String
        let user: UserRef
    }

    enum Status: String, Hashable, Sendable, OpenEnum {
        case pending, approved, other
    }

    static let maxLength = 1000
    static let maxAttachments = 5
    static let maxAttachmentBytes = 5 * 1024 * 1024

    let id: String
    let stationId: Int?
    let content: String
    let status: Status?
    let attachments: [Attachment]?
    let createdAt: Date
    let author: UserRef?
    let station: StationRef?
    let mentions: [Mention]?

    var isPending: Bool { status == .pending }
}
