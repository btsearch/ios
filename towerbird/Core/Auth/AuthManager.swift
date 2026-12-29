import AuthenticationServices
import Foundation
import Observation
import os

enum AccountChange: Equatable {
    case signedIn(replacing: Bool)
    case signedOut
}

@MainActor
@Observable
final class AuthManager {
    private(set) var isSignedIn: Bool
    private(set) var me: Me?
    private(set) var isSigningIn = false
    private(set) var offersReporting: Bool
    private var grantedScopes: Set<String>
    @ObservationIgnored private var sessionGeneration = 0
    @ObservationIgnored private var accountObservers: [@MainActor (AccountChange) -> Void] = []
    @ObservationIgnored private var accountSwitchObservers: [@MainActor () -> Void] = []
    @ObservationIgnored private var replacedAccountID: String?

    private let tokens: TokenStore
    private let api: APIClient
    private let server: Server

    init(tokens: TokenStore, api: APIClient, server: Server) {
        self.tokens = tokens
        self.api = api
        self.server = server
        isSignedIn = tokens.startsSignedIn
        grantedScopes = tokens.startsSignedIn ? tokens.startingScopes : []
        offersReporting = SignInScopes(server: server).asks(for: .reporting)
        tokens.onSessionEnd { [weak self] in await self?.didSignOut() }
    }

    var holdsObservationScope: Bool { grantedScopes.isSuperset(of: OAuthConfig.observationScopes) }

    var holdsReportingScopes: Bool { grantedScopes.isSuperset(of: OAuthConfig.reportingScopes) }

    func observeAccount(_ observer: @escaping @MainActor (AccountChange) -> Void) {
        accountObservers.append(observer)
    }

    func observeAccountSwitch(_ observer: @escaping @MainActor () -> Void) {
        accountSwitchObservers.append(observer)
    }

    func signIn(authenticate: (URL) async throws -> URL) async -> String? {
        guard server.canSignIn else { return APIError.notConfigured(server).errorDescription }
        isSigningIn = true
        defer { isSigningIn = false }
        let wasSignedIn = isSignedIn

        let scopes = SignInScopes(server: server)
        var attempts = scopes.attempts[...]
        var optional = attempts.removeFirst()
        do {
            var outcome = try await authorize(asking: OAuthConfig.scopes(with: optional), authenticate: authenticate)
            while case .refused("invalid_scope", _) = outcome, let next = attempts.popFirst() {
                optional = next
                outcome = try await authorize(asking: OAuthConfig.scopes(with: optional), authenticate: authenticate)
            }
            if case .granted = outcome { scopes.noteRefused(scopes.optional.filter { !optional.contains($0) }) }
            switch outcome {
            case let .granted(code, verifier):
                try await tokens.exchange(code: code, verifier: verifier, scopes: OAuthConfig.scopes(with: optional))
            case .cancelled:
                return nil
            case let .refused(_, message), let .failed(message):
                return message
            }
            let granted = await tokens.grantedScopes()
            sessionGeneration &+= 1
            let replacing = wasSignedIn && isSignedIn
            if replacing {
                replacedAccountID = accountID ?? replacedAccountID
                forgetAccount()
            }
            isSignedIn = true
            grantedScopes = granted
            offersReporting = scopes.asks(for: .reporting)
            accountDidChange(.signedIn(replacing: replacing))
            await refreshMe()
            return nil
        } catch is CancellationError {
            return nil
        } catch let error as ASWebAuthenticationSessionError where error.code == .canceledLogin {
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    private enum AuthorizationOutcome {
        case granted(code: String, verifier: String)
        case cancelled
        case refused(error: String, message: String)
        case failed(String)
    }

    private func authorize(asking scopes: [String], authenticate: (URL) async throws -> URL) async throws -> AuthorizationOutcome {
        let pkce = PKCE()
        let callback = try await authenticate(authorizeURL(scopes: scopes, pkce: pkce))
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let value = { (name: String) in items.first { $0.name == name }?.value }

        if let error = value("error") {
            if error == "access_denied" { return .cancelled }
            let message = value("error_description") ?? String(localized: "The server reported “\(error)”. Try again.")
            return value("state") == pkce.state ? .refused(error: error, message: message) : .failed(message)
        }
        guard value("state") == pkce.state else { return .failed(String(localized: "Sign-in was interrupted. Try again.")) }
        if let issuer = value("iss"), issuer != server.oauthIssuer {
            return .failed(String(localized: "The sign-in response came from a different server. Try again."))
        }
        guard let code = value("code") else { return .failed(String(localized: "Couldn't sign in. Try again.")) }
        return .granted(code: code, verifier: pkce.verifier)
    }

    private func authorizeURL(scopes: [String], pkce: PKCE) -> URL {
        var components = URLComponents(url: server.authorizeURL, resolvingAgainstBaseURL: false)!
        components.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: server.oauthClientID),
            URLQueryItem(name: "redirect_uri", value: OAuthConfig.redirectURI),
            URLQueryItem(name: "scope", value: scopes.joined(separator: " ")),
            URLQueryItem(name: "state", value: pkce.state),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "code_challenge_method", value: "S256")
        ]
        return components.url!
    }

    func signOut() async {
        let signedOut = accountID
        await tokens.signOut()
        if let signedOut { server.storage.erase(account: signedOut) }
    }

    private func didSignOut() {
        sessionGeneration &+= 1
        isSignedIn = false
        grantedScopes = []
        replacedAccountID = nil
        forgetAccount()
        SignInScopes(server: server).forgetRefusals()
        offersReporting = true
        accountDidChange(.signedOut)
    }

    private func forgetAccount() {
        me = nil
        UserDefaults.standard.removeObject(forKey: server.storage.key(.accountID))
    }

    private func accountDidChange(_ change: AccountChange) {
        for observer in accountObservers { observer(change) }
    }

    func authorizationLease(for url: URL, rejecting rejected: String?) async -> AuthorizationLease? {
        guard isSignedIn else { return nil }
        return await tokens.authorizationLease(for: url, rejecting: rejected)
    }

    var accountID: String? {
        guard isSignedIn else { return nil }
        return me?.id ?? UserDefaults.standard.string(forKey: server.storage.key(.accountID))
    }

    func refreshMe() async {
        guard isSignedIn else { return }
        let generation = sessionGeneration
        do {
            let fetched = try await api.data(Endpoint(.get, "/me", auth: .required), as: Me.self)
            guard isSignedIn, generation == sessionGeneration else { return }
            me = fetched
            UserDefaults.standard.set(fetched.id, forKey: server.storage.key(.accountID))
            let replaced = replacedAccountID
            replacedAccountID = nil
            if let replaced, replaced != fetched.id {
                for observer in accountSwitchObservers { observer() }
            }
        } catch let error as APIError where error.isUnauthorized {
            guard generation == sessionGeneration else { return }
            await tokens.signOutLocally()
        } catch {
            Logger.auth.error("Account not refreshed: \(error.localizedDescription)")
        }
    }
}
