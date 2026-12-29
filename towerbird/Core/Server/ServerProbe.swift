import Foundation

enum ServerProbe {
    enum Failure: LocalizedError {
        case unreachable(host: String, reason: String)
        case notBTSearch(host: String)

        var errorDescription: String? {
            switch self {
            case let .unreachable(host, reason): return String(localized: "Couldn't reach \(host). \(reason)")
            case let .notBTSearch(host): return String(localized: "\(host) doesn't look like a BTSearch server.")
            }
        }
    }

    private struct Discovery: Decodable {
        let issuer: String
        let authorization_endpoint: URL
        let token_endpoint: URL
        let revocation_endpoint: URL?
    }

    // Any web server can answer 200, so this decodes `/settings`, which works even in maintenance
    static func check(_ server: Server) async throws -> Server {
        let configuration = URLSessionConfiguration.api(.ephemeral)
        configuration.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        async let discovered = discoverAuth(on: server, session: session)
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(from: server.apiURL.appending(path: "settings"))
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch {
            throw Failure.unreachable(host: server.host, reason: error.localizedDescription)
        }
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              (try? JSONDecoder.api.decode(Envelope<SiteSettings>.self, from: data)) != nil
        else { throw Failure.notBTSearch(host: server.host) }

        var connected = server
        connected.auth = await discovered
        return connected
    }

    private static func discoverAuth(on server: Server, session: URLSession) async -> Server.AuthEndpoints? {
        guard let result = try? await session.data(from: server.web(".well-known/oauth-authorization-server")),
              let http = result.1 as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let document = try? JSONDecoder().decode(Discovery.self, from: result.0),
              belongs(document.authorization_endpoint, to: server), belongs(document.token_endpoint, to: server)
        else { return nil }
        return Server.AuthEndpoints(
            issuer: document.issuer,
            authorize: document.authorization_endpoint,
            token: document.token_endpoint,
            revoke: document.revocation_endpoint.flatMap { belongs($0, to: server) ? $0 : nil }
        )
    }

    // The server's domain or one above or below it, so discovery can't send tokens elsewhere
    static func belongs(_ url: URL, to server: Server) -> Bool {
        guard url.scheme == "https", let host = url.host()?.lowercased(), let own = server.webURL.host()?.lowercased() else {
            return false
        }
        return host == own || host.hasSuffix("." + own) || (host.contains(".") && own.hasSuffix("." + host))
    }
}
