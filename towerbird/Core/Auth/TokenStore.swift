import Foundation
import os
import Synchronization

struct OAuthTokens: Codable, Sendable {
    var accessToken: String
    var refreshToken: String?
    var expiresAt: Date
    var scope: String?

    static let freshMargin: TimeInterval = 60

    var isFresh: Bool { expiresAt.timeIntervalSinceNow > Self.freshMargin }

    var grantedScopes: Set<String> { Set((scope ?? "").split(separator: " ").map(String.init)) }
}

struct AuthorizationLease: Equatable, Sendable {
    let authorization: String
    let expiresAt: Date
}

private struct TokenResponse: Decodable {
    let access_token: String
    let expires_in: Double?
    let refresh_token: String?
    let scope: String?
}

private struct OAuthErrorResponse: Decodable {
    let error: String
    let error_description: String?
}

// Refresh tokens rotate, and replaying an old one revokes them all
actor TokenStore {
    private let server: Server
    private let account: String

    private var tokens: OAuthTokens?
    private var refreshTask: Task<OAuthTokens, Error>?
    private var sessionGeneration = 0
    private var possiblyRotatedToken: String?
    private let sessionEndHandlers = Mutex<[@Sendable () async -> Void]>([])
    private let session: URLSession
    nonisolated let startsSignedIn: Bool
    nonisolated let startingScopes: Set<String>

    init(server: Server) {
        self.init(server: server, stored: Self.storedTokens(account: server.storage.tokensAccount))
    }

    init(server: Server, stored: OAuthTokens?, session: URLSession = URLSession(configuration: .api(.ephemeral))) {
        self.server = server
        account = server.storage.tokensAccount
        self.session = session
        tokens = stored
        startsSignedIn = stored != nil
        startingScopes = stored?.grantedScopes ?? []
    }

    func grantedScopes() -> Set<String> {
        tokens?.grantedScopes ?? []
    }

    nonisolated func onSessionEnd(_ handler: @escaping @Sendable () async -> Void) {
        sessionEndHandlers.withLock { $0.append(handler) }
    }

    func authorization(for url: URL) async -> String? {
        guard isServerOrigin(url), let token = try? await accessToken() else { return nil }
        return "Bearer \(token)"
    }

    func authorizationLease(for url: URL, rejecting rejected: String? = nil) async -> AuthorizationLease? {
        guard isServerOrigin(url), let current = tokens else { return nil }
        let rejectedToken = rejected.map { String($0.trimmingPrefix("Bearer ")) }
        do {
            let fresh = rejectedToken == nil && current.isFresh ? current : try await refresh(rejecting: rejectedToken)
            return AuthorizationLease(authorization: "Bearer \(fresh.accessToken)", expiresAt: fresh.expiresAt)
        } catch {
            return nil
        }
    }

    private func isServerOrigin(_ url: URL) -> Bool {
        let origin = server.webURL
        return url.scheme == origin.scheme && url.host() == origin.host() && url.port == origin.port
    }

    func accessToken() async throws -> String? {
        guard let current = tokens else { return nil }
        if current.isFresh { return current.accessToken }
        return try await refresh().accessToken
    }

    @discardableResult
    func refresh(rejecting rejected: String? = nil) async throws -> OAuthTokens {
        if let refreshTask { return try await refreshTask.value }
        if let current = tokens, let rejected, current.accessToken != rejected, current.isFresh { return current }
        if let stored = Self.storedTokens(account: account), stored.refreshToken != tokens?.refreshToken {
            tokens = stored
            if stored.isFresh, stored.accessToken != rejected { return stored }
        }
        // Without a client ID the server would reject the refresh and sign the user out for good
        guard server.canSignIn else { throw APIError.notConfigured(server) }
        guard let refreshToken = tokens?.refreshToken else {
            await signOutLocally()
            throw APIError.unauthorized(host: server.host)
        }

        let generation = sessionGeneration
        let scope = tokens?.scope
        let task = Task { () throws -> OAuthTokens in
            do {
                let fresh = try await self.requestTokens([
                    "grant_type": "refresh_token",
                    "refresh_token": refreshToken,
                    "client_id": self.server.oauthClientID
                ], previousRefreshToken: refreshToken, previousScope: scope)
                return try self.store(fresh, inSession: generation)
            } catch let error as APIError {
                // A mistyped client ID doesn't end the grant, it works again once the ID is fixed
                if case let .http(_, code, _) = error, code == "invalid_client" { throw APIError.notConfigured(server) }
                if error.leavesResultUnknown { self.possiblyRotatedToken = refreshToken }
                if error.endsSession { await self.signOutLocally(inSession: generation) }
                throw error
            }
        }
        refreshTask = task
        defer { if sessionGeneration == generation { refreshTask = nil } }
        return try await task.value
    }

    func exchange(code: String, verifier: String, scopes: [String]) async throws {
        let fresh = try await requestTokens([
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": OAuthConfig.redirectURI,
            "client_id": server.oauthClientID,
            "code_verifier": verifier
        ], previousRefreshToken: nil, previousScope: scopes.joined(separator: " "))
        await finishRefreshing()
        let previous = revocableToken
        sessionGeneration += 1
        refreshTask = nil
        store(fresh)
        if let previous, previous != fresh.refreshToken { revoke(previous) }
    }

    func signOut() async {
        let generation = sessionGeneration
        await finishRefreshing()
        if sessionGeneration != generation, tokens == nil { return }
        let refreshToken = revocableToken
        await endSession()
        if let refreshToken { revoke(refreshToken) }
    }

    // Revoking a token the server has already rotated ends every session of this client
    private var revocableToken: String? {
        guard let refreshToken = tokens?.refreshToken, refreshToken != possiblyRotatedToken else { return nil }
        return refreshToken
    }

    private func finishRefreshing() async {
        while let running = refreshTask {
            _ = try? await running.value
            if refreshTask == running { return }
        }
    }

    private func revoke(_ refreshToken: String) {
        let request = Self.formRequest(server.revokeURL, fields: [
            "token": refreshToken,
            "token_type_hint": "refresh_token",
            "client_id": server.oauthClientID
        ])
        Task.detached { [session] in _ = try? await session.data(for: request) }
    }

    func signOutLocally() async {
        guard tokens != nil else { return }
        await endSession()
    }

    private func endSession() async {
        sessionGeneration += 1
        refreshTask = nil
        tokens = nil
        Keychain.delete(account)
        for handler in sessionEndHandlers.withLock({ $0 }) { await handler() }
    }

    private func signOutLocally(inSession generation: Int) async {
        guard sessionGeneration == generation else { return }
        await signOutLocally()
    }

    private static func storedTokens(account: String) -> OAuthTokens? {
        do {
            return try Keychain.data(for: account).map { try JSONDecoder().decode(OAuthTokens.self, from: $0) }
        } catch {
            Logger.auth.error("Saved sign-in unreadable: \(String(describing: error))")
            return nil
        }
    }

    private func store(_ fresh: OAuthTokens) {
        tokens = fresh
        possiblyRotatedToken = nil
        do {
            try Keychain.set(JSONEncoder().encode(fresh), for: account)
        } catch {
            Logger.auth.error("Sign-in not saved: \(String(describing: error))")
        }
    }

    private func store(_ fresh: OAuthTokens, inSession generation: Int) throws -> OAuthTokens {
        guard sessionGeneration == generation else {
            if let tokens { return tokens }
            throw APIError.unauthorized(host: server.host)
        }
        store(fresh)
        return fresh
    }

    private func requestTokens(_ form: [String: String], previousRefreshToken: String?, previousScope: String?) async throws -> OAuthTokens {
        let request = Self.formRequest(server.tokenURL, fields: form)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.transport(error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse else { throw APIError.transport(String(localized: "No response from \(server.host).")) }
        guard (200..<300).contains(http.statusCode) else {
            let oauthError = try? JSONDecoder().decode(OAuthErrorResponse.self, from: data)
            throw APIError.http(status: http.statusCode, code: oauthError?.error, message: APIError.Message(text: oauthError?.error_description, host: server.host))
        }
        let body: TokenResponse
        do {
            body = try JSONDecoder().decode(TokenResponse.self, from: data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
        return OAuthTokens(
            accessToken: body.access_token,
            refreshToken: body.refresh_token ?? previousRefreshToken,
            expiresAt: Date().addingTimeInterval(body.expires_in ?? 3600),
            scope: body.scope ?? previousScope
        )
    }

    private static func formRequest(_ url: URL, fields: [String: String]) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = formBody(fields)
        return request
    }

    private static func formBody(_ fields: [String: String]) -> Data {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        let joined = fields
            .map { key, value in
                "\(key.addingPercentEncoding(withAllowedCharacters: allowed) ?? key)=\(value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value)"
            }
            .joined(separator: "&")
        return Data(joined.utf8)
    }
}
