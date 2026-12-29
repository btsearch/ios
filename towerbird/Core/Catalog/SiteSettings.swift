import Foundation

struct SiteSettings: Decodable, Hashable, Sendable {
    struct Features: Decodable, Hashable, Sendable {
        let submissions: Bool?
        let photoUploads: Bool?
        let comments: Bool?
        let lists: Bool?
        let observations: Bool?
    }

    struct Announcement: Decodable, Hashable, Sendable {
        enum Kind: String, Hashable, Sendable, OpenEnum {
            case info, warning, error

            static var other: Kind { .info }
        }

        let isEnabled: Bool
        let type: Kind?
        let message: String?

        var kind: Kind { type ?? .info }
    }

    // Route prefixes such as `/api/v2/stations/:id/comments`, sent to admins only
    struct Access: Decodable, Hashable, Sendable {
        let openRoutes: [String]
        let disabledRoutes: [String]
    }

    let isMaintenanceMode: Bool
    let isSignInRequired: Bool?
    let isSignUpApprovalRequired: Bool?
    let features: Features?
    let announcement: Announcement?
    let access: Access?

    func offers(_ feature: SiteFeature, signedIn: Bool) -> Bool {
        feature.flag(in: features) != false && allows(feature.route, signedIn: signedIn)
    }

    func allows(_ route: String, signedIn: Bool) -> Bool {
        guard let access else { return true }
        if access.disabledRoutes.contains(where: { route.hasPrefix($0) }) { return false }
        guard isSignInRequired == true, !signedIn else { return true }
        return access.openRoutes.contains { route.hasPrefix($0) }
    }
}

enum SiteFeature {
    case lists, comments, submissions

    fileprivate var route: String {
        switch self {
        case .lists: "/api/v2/lists"
        case .comments: "/api/v2/stations/:id/comments"
        case .submissions: "/api/v2/submissions"
        }
    }

    fileprivate func flag(in features: SiteSettings.Features?) -> Bool? {
        switch self {
        case .lists: return features?.lists
        case .comments: return features?.comments
        case .submissions: return features?.submissions
        }
    }
}
