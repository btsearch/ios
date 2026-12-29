import Foundation
import Testing
@testable import towerbird

struct APIRequestTests {
    @Test
    func onlyPostsGetAnIdempotencyKey() throws {
        let first = Endpoint(.post, "/submissions")
        let second = Endpoint(.post, "/submissions")
        let key = try #require(first.idempotencyKey)
        #expect(UUID(uuidString: key) != nil)
        #expect(first.idempotencyKey != second.idempotencyKey)
        for method in [HTTPMethod.get, .put, .patch, .delete] {
            #expect(Endpoint(method, "/x").idempotencyKey == nil, "\(method.rawValue)")
        }
    }

    @Test
    func aGuestRequestCarriesNoTokenEvenWhileSignedIn() async throws {
        let server = try Server.parse("guest-request-tests.invalid").get()
        let tokens = TokenStore(server: server, stored: OAuthTokens(accessToken: "t", refreshToken: nil, expiresAt: .now.addingTimeInterval(3600)))
        let api = APIClient(tokens: tokens, server: server)

        let guest = try await api.prepared(Endpoint(.get, "/observed/sites", auth: .guest))
        let signedIn = try await api.prepared(Endpoint(.get, "/stations"))

        #expect(guest.request.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(guest.sentToken == nil)
        #expect(signedIn.request.value(forHTTPHeaderField: "Authorization") == "Bearer t")
    }

    @Test
    func anErrorNamesTheServerThatAnsweredIt() {
        #expect(APIError.unauthorized(host: "bts.example.org").errorDescription?.contains("bts.example.org") == true)
        #expect(APIError.maintenance(host: "bts.example.org").errorDescription?.contains("bts.example.org") == true)
        let disabled = APIError.http(status: 403, code: "FEATURE_DISABLED", message: .init(text: nil, host: "bts.example.org"))
        #expect(disabled.errorDescription?.contains("bts.example.org") == true)
        #expect(APIError.unauthorized(host: "a").isUnauthorized)
        #expect(!APIError.maintenance(host: "a").isUnauthorized)
    }

    @Test
    func queryItemsLeaveOutMissingAndEmptyValuesAndJoinLists() {
        var query: [URLQueryItem] = []
        query.add("q", nil)
        query.add("q", "")
        query.add("operatorIds", list: [Int]())
        query.add("operatorIds", list: [3, 1])
        query.add("listId", "l1")
        #expect(query == [URLQueryItem(name: "operatorIds", value: "3,1"), URLQueryItem(name: "listId", value: "l1")])
    }

    @Test
    func searchTextIsTrimmedAndCapped() {
        #expect(" kraków ".apiSearchText == "kraków")
        #expect("  ".apiSearchText.isEmpty)
        #expect(String(repeating: "a", count: 600).apiSearchText.count == 500)
        #expect(TowerbirdService.searchQueryItem(" kraków ") == URLQueryItem(name: "q", value: "kraków"))
    }

    @Test
    func aUsernameIsOnePathSegment() {
        #expect("jan/kowalski".urlPathSegment == "jan%2Fkowalski")
        #expect("zażółć".urlPathSegment == "za%C5%BC%C3%B3%C5%82%C4%87")
        #expect("a b?".urlPathSegment == "a%20b%3F")
    }

    @Test(arguments: [
        (APIError.unauthorized(host: "h"), true),
        (.http(status: 401, code: "UNAUTHORIZED", message: .init(text: nil, host: "h")), true),
        (.http(status: 400, code: "invalid_grant", message: .init(text: nil, host: "h")), true),
        (.http(status: 400, code: nil, message: .init(text: nil, host: "h")), false),
        (.http(status: 401, code: nil, message: .init(text: nil, host: "h")), false),
        (.http(status: 403, code: "FORBIDDEN", message: .init(text: nil, host: "h")), false),
        (.http(status: 500, code: "INTERNAL", message: .init(text: nil, host: "h")), false),
        (.transport("offline"), false),
        (.notConfigured(.official), false),
        (.maintenance(host: "h"), false),
    ] as [(APIError, Bool)])
    func onlyARejectedGrantEndsTheSession(_ error: APIError, _ ends: Bool) {
        #expect(error.endsSession == ends)
    }

    @Test(arguments: [
        (APIError.transport("offline"), true),
        (.decoding("bad"), true),
        (.rateLimited(retryAfter: 5), true),
        (.http(status: 500, code: nil, message: .init(text: nil, host: "h")), true),
        (.http(status: 503, code: nil, message: .init(text: nil, host: "h")), true),
        (.http(status: 409, code: "DUPLICATE_REQUEST", message: .init(text: nil, host: "h")), true),
        (.http(status: 409, code: "CONFLICT", message: .init(text: nil, host: "h")), false),
        (.http(status: 422, code: "VALIDATION_ERROR", message: .init(text: "Bad name", host: "h")), false),
        (.http(status: 404, code: "NOT_FOUND", message: .init(text: nil, host: "h")), false),
    ] as [(APIError, Bool)])
    func onlyAnOrdinaryClientErrorProvesNothingWasStored(_ error: APIError, _ unknown: Bool) {
        #expect(error.leavesResultUnknown == unknown)
    }

    @Test
    func theServersMessageIsShownForAnUnknownCode() {
        let error = APIError.http(status: 422, code: "VALIDATION_ERROR", message: .init(text: "Bad name", details: [APIError.Detail(field: "name", validationMessage: "Too long")], host: "h"))
        #expect(error.errorDescription == "Bad name")
        let conflict = APIError.http(status: 409, code: "CONFLICT", message: .init(text: "Already on the list", host: "h"))
        #expect(conflict.errorDescription == "Already on the list")
        let silent = APIError.http(status: 404, code: "NOT_FOUND", message: .init(text: "Station 1 not found", host: "h"))
        #expect(silent.errorDescription == String(localized: "This item no longer exists."))
    }

    @Test
    func aRateLimitNamesTheWaitWhenItIsKnown() {
        let known = APIError.rateLimited(retryAfter: 30).errorDescription ?? ""
        let unknown = APIError.rateLimited(retryAfter: nil).errorDescription ?? ""
        #expect(known != unknown)
        #expect(known.contains("30"))
    }
}
