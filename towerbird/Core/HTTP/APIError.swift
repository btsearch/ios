import Foundation

enum APIError: LocalizedError, Sendable, Equatable {
    struct Message: Sendable, Equatable {
        let text: String?
        let details: [Detail]
        let host: String

        init(text: String?, details: [Detail] = [], host: String) {
            self.text = text
            self.details = details
            self.host = host
        }
    }

    struct Detail: Decodable, Sendable, Equatable {
        let field: String?
        let validationMessage: String?
    }

    case http(status: Int, code: String?, message: Message)
    case rateLimited(retryAfter: TimeInterval?)
    case maintenance(host: String)
    case unauthorized(host: String)
    case notConfigured(Server)
    case decoding(String)
    case transport(String)

    var errorDescription: String? {
        switch self {
        case let .http(status, code, message):
            switch code {
            case "NOT_FOUND": return String(localized: "This item no longer exists.")
            case "FEATURE_DISABLED": return String(localized: "This feature is turned off on \(message.host) right now.")
            case "TWO_FACTOR_REQUIRED": return String(localized: "Your account needs two-factor authentication. Set it up on \(message.host).")
            case "LIST_LIMIT_REACHED": return String(localized: "List limit reached. Delete a list to create a new one.")
            case "TEXT_NOT_ALLOWED": return String(localized: "The text contains words that aren't allowed. Change it and try again.")
            case "DUPLICATE_REQUEST": return String(localized: "Your previous attempt is still being processed. Try again in a moment.")
            case "DUPLICATE_ENTRY", "CONFLICT": return message.text ?? String(localized: "This entry already exists.")
            case "INSUFFICIENT_PERMISSIONS", "FORBIDDEN": return String(localized: "You don't have permission to do this.")
            default: return message.text ?? String(localized: "Server error (\(status)). Try again.")
            }
        case let .rateLimited(retryAfter):
            if let retryAfter, let seconds = Int(exactly: retryAfter.rounded(.towardZero)) {
                let wait = Duration.seconds(seconds).formatted(.units(allowed: [.minutes, .seconds], width: .wide))
                return String(localized: "Too many requests. Try again in \(wait).")
            }
            return String(localized: "Too many requests. Try again in a moment.")
        case let .maintenance(host): return String(localized: "\(host) is down for maintenance. Try again later.")
        case let .unauthorized(host): return String(localized: "Sign in with \(host) to continue.")
        case let .notConfigured(server):
            if server.isOfficial {
                return String(localized: "Sign-in isn't available in this version of the app. Update the app or try again later.")
            }
            return String(localized: "Sign-in isn't set up for \(server.host). Add the app's client ID on the Server page in the You tab.")
        case .decoding: return String(localized: "The server sent data this version of the app can't read.")
        case let .transport(message): return message
        }
    }

    // Only an `.http` 4xx other than DUPLICATE_REQUEST proves the server stored nothing
    var leavesResultUnknown: Bool {
        guard case let .http(status, code, _) = self else { return true }
        return status >= 500 || code == "DUPLICATE_REQUEST"
    }

    var isUnauthorized: Bool {
        if case .unauthorized = self { true } else { false }
    }

    var endsSession: Bool {
        switch self {
        case .unauthorized: true
        case let .http(status, code, _): (status == 400 || status == 401) && code != nil
        default: false
        }
    }
}
