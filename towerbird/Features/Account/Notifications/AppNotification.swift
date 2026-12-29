import CoreLocation
import Foundation

struct AppNotification: Decodable, Identifiable, Hashable, Sendable {
    enum Kind: String, Hashable, Sendable, OpenEnum {
        case submissionAccepted, submissionRejected, submissionPhotoUploadFailed, submissionCreated
        case stationCellsChanged, stationPhotosAdded, stationCommentApproved, commentMention, officialPermitsChanged
        case other
    }

    struct Site: Decodable, Hashable, Sendable {
        struct Place: Decodable, Hashable, Sendable {
            let latitude: Double?
            let longitude: Double?
            let city: String?
            let address: String?

            var coordinate: CLLocationCoordinate2D? { .at(latitude: latitude, longitude: longitude) }
        }

        // Nil when the station isn't created yet or was deleted
        let id: Int?
        let siteId: String?
        let operatorId: Int?
        let location: Place?
    }

    struct CellCounts: Decodable, Hashable, Sendable {
        let added: Int
        let removed: Int
        let updated: Int
    }

    struct PermitCounts: Decodable, Hashable, Sendable {
        let added: Int
        let removed: Int
    }

    struct SubmissionRef: Decodable, Hashable, Sendable {
        let id: String
        let action: Submission.Action

        private enum CodingKeys: String, CodingKey {
            case id, action
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decode(String.self, forKey: .id)
            action = try container.decodeIfPresent(Submission.Action.self, forKey: .action) ?? .other
        }
    }

    let id: String
    let type: Kind
    var isRead: Bool
    let createdAt: Date
    let updatedAt: Date?
    let count: Int?
    let station: Site?
    let officialSite: Site?
    let submission: SubmissionRef?
    let reviewer: UserRef?
    let submitter: UserRef?
    let author: UserRef?
    let commentId: Comment.ID?
    let reviewNote: String?
    let cells: CellCounts?
    let permits: PermitCounts?
    let officialSitesAdded: Int?
    let isRemovedFromRegister: Bool?
}
