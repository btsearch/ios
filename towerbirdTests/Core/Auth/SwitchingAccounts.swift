import Foundation
import Synchronization
import Testing
@testable import towerbird

@MainActor
final class SwitchingAccounts {
    final class Switch: Sendable {
        private let state = Mutex(false)

        var isOn: Bool {
            get { state.withLock { $0 } }
            set { state.withLock { $0 = newValue } }
        }
    }

    let auth: AuthManager
    let service: TowerbirdService
    let losesProfiles = Switch()
    private let server: Server

    init(
        _ host: String,
        unreadCounts: [String: Int] = [:],
        answer: @escaping @Sendable (_ request: URLRequest, _ account: String) -> StubURLProtocol.Answer? = { _, _ in nil }
    ) throws {
        var server = try Server.parse(host).get()
        server.clientID = "custom-client"
        self.server = server
        Self.forget(server)
        // The sign-in code doubles as the access token and the account ID
        let configuration = StubURLProtocol.configuration(for: server) { [losesProfiles] request, form in
            if let code = form["code"] { return (200, #"{"access_token":"\#(code)","refresh_token":"r-\#(code)","expires_in":3600}"#) }
            let account = request.value(forHTTPHeaderField: "Authorization")?.replacingOccurrences(of: "Bearer ", with: "") ?? ""
            switch request.url?.lastPathComponent {
            case "me": return losesProfiles.isOn ? (500, "{}") : (200, #"{"data":{"id":"\#(account)"}}"#)
            case "unread-count": return unreadCounts[account].map { (200, #"{"data":{"count":\#($0)}}"#) }
            default: return answer(request, account) ?? (200, "{}")
            }
        }
        let tokens = TokenStore(server: server, stored: nil, session: URLSession(configuration: configuration))
        let api = APIClient(tokens: tokens, server: server, configuration: configuration)
        auth = AuthManager(tokens: tokens, api: api, server: server)
        service = TowerbirdService(api: api)
    }

    func signIn(as account: String) async {
        let failure = await auth.signIn { url in
            let state = url.queryValue("state") ?? ""
            return try #require(URL(string: OAuthConfig.redirectURI + "?state=\(state)&code=\(account)"))
        }
        #expect(failure == nil)
    }

    private nonisolated static func forget(_ server: Server) {
        Keychain.delete(server.storage.tokensAccount)
        UserDefaults.standard.removeObject(forKey: server.storage.key(.accountID))
    }

    deinit {
        Self.forget(server)
    }
}
