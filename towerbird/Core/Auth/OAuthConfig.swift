import Foundation

enum OAuthConfig {
    static let officialClientID = "fELuZFlgNyhudcywjUeocJIWCtSLITPG"

    static let callbackScheme = "dev.ririxi.btsearch"
    static let redirectURI = callbackScheme + ":/oauth/callback"

    static let scopes = [
        "openid", "profile", "offline_access",
        "read:stations", "read:cells", "read:locations", "read:operators", "read:bands", "read:regions",
        "read:official_permits", "read:microwave_links", "read:stats", "read:user_lists", "read:submissions",
        "create:comments", "update:comments", "delete:comments",
        "create:user_lists", "update:user_lists", "delete:user_lists",
        "create:submissions", "update:submissions", "delete:submissions"
    ]

    static let observationScopes = ["read:observations"]
    static let reportingScopes = ["create:reports", "read:blocks", "create:blocks", "delete:blocks"]

    static func scopes(with optional: [OptionalScopes]) -> [String] {
        scopes + optional.flatMap(\.names)
    }
}

extension Server {
    var oauthClientID: String {
        isOfficial ? OAuthConfig.officialClientID : (clientID ?? "")
    }

    var canSignIn: Bool { !oauthClientID.isEmpty }

    var oauthIssuer: String { auth?.issuer ?? webURL.absoluteString + "/api/v1/auth" }

    var authorizeURL: URL { auth?.authorize ?? webURL.appending(path: "api/v1/auth/oauth2/authorize") }

    var tokenURL: URL { auth?.token ?? webURL.appending(path: "api/v1/auth/oauth2/token") }

    var revokeURL: URL { auth?.revoke ?? webURL.appending(path: "api/v1/auth/oauth2/revoke") }
}
