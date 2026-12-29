import Foundation
import Synchronization
import Testing
@testable import towerbird

struct APIClientTests {
    private final class SentAuthorizations: Sendable {
        private let values = Mutex<[String?]>([])

        var all: [String?] { values.withLock { $0 } }

        func append(_ value: String?) {
            values.withLock { $0.append(value) }
        }
    }

    private final class SignedInClient: Sendable {
        let api: APIClient
        let tokens: TokenStore
        let sent = SentAuthorizations()
        private let server: Server

        init(_ host: String, refresh: StubURLProtocol.Answer, accepts: @escaping @Sendable (_ authorization: String?) -> Bool) throws {
            var server = try Server.parse(host).get()
            server.clientID = "custom-client"
            Keychain.delete(server.storage.tokensAccount)
            self.server = server
            let configuration = StubURLProtocol.configuration(for: server) { [sent] request, form in
                if form["grant_type"] == "refresh_token" { return refresh }
                let authorization = request.value(forHTTPHeaderField: "Authorization")
                sent.append(authorization)
                return accepts(authorization) ? (200, "{}") : (401, "{}")
            }
            let stored = OAuthTokens(accessToken: "old", refreshToken: "r-old", expiresAt: .distantFuture)
            tokens = TokenStore(server: server, stored: stored, session: URLSession(configuration: configuration))
            api = APIClient(tokens: tokens, server: server, configuration: configuration)
        }

        deinit {
            Keychain.delete(server.storage.tokensAccount)
        }
    }

    private static let renewed: StubURLProtocol.Answer = (200, #"{"access_token":"new","refresh_token":"r-new","expires_in":3600}"#)

    @Test
    func aRejectedTokenIsRenewedAndTheRequestSentAgain() async throws {
        let client = try SignedInClient("retry-tests.invalid", refresh: Self.renewed) { $0 == "Bearer new" }

        _ = try await client.api.raw(Endpoint(.get, "/stations"))

        #expect(client.sent.all == ["Bearer old", "Bearer new"])
    }

    @Test
    func aRequestRejectedWithTheRenewedTokenTooIsNotSentAThirdTime() async throws {
        let client = try SignedInClient("retry-once-tests.invalid", refresh: Self.renewed) { _ in false }

        await #expect(throws: APIError.unauthorized(host: "retry-once-tests.invalid")) {
            try await client.api.raw(Endpoint(.get, "/stations"))
        }

        #expect(client.sent.all == ["Bearer old", "Bearer new"])
    }

    @Test
    func aPublicRequestIsSentAsAGuestWhenTheSignInHasEnded() async throws {
        let client = try SignedInClient("guest-fallback-tests.invalid", refresh: (400, #"{"error":"invalid_grant"}"#)) { $0 == nil }

        _ = try await client.api.raw(Endpoint(.get, "/stations"))

        #expect(client.sent.all == ["Bearer old", nil])
        #expect(try await client.tokens.accessToken() == nil)
    }

    @Test
    func aFailedRenewalNeverTurnsAFilteredReadIntoAGuests() async throws {
        let client = try SignedInClient("filtered-read-tests.invalid", refresh: (500, "{}")) { $0 == nil }

        await #expect(throws: APIError.self) {
            try await client.api.raw(Endpoint(.get, "/stations/1/comments", auth: .optionalButNeverDowngraded))
        }

        #expect(client.sent.all == ["Bearer old"])
    }

    @Test
    func aFilteredReadIsSentAsAGuestOnceTheSignInHasEnded() async throws {
        let client = try SignedInClient("filtered-ended-tests.invalid", refresh: (400, #"{"error":"invalid_grant"}"#)) { $0 == nil }

        _ = try await client.api.raw(Endpoint(.get, "/stations/1/comments", auth: .optionalButNeverDowngraded))

        #expect(client.sent.all == ["Bearer old", nil])
    }
}
