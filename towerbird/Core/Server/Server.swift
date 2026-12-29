import Foundation

struct Server: Codable, Hashable, Sendable {
    let host: String
    var clientID: String?
    var auth: AuthEndpoints?

    struct AuthEndpoints: Codable, Hashable, Sendable {
        let issuer: String
        let authorize: URL
        let token: URL
        let revoke: URL?
    }

    static let official = Server(host: "btsearch.pl")

    private init(host: String) {
        self.host = host
    }

    var isOfficial: Bool { host == Self.official.host }

    var webURL: URL { URL(string: "https://\(host)") ?? URL(filePath: "/") }

    var apiURL: URL { webURL.appending(path: "api/v2") }

    func web(_ path: String) -> URL {
        URL(string: "https://\(host)/\(path)") ?? webURL
    }

    func uploadURL(_ path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("https://") || path.hasPrefix("http://") { return URL(string: path) }
        let site = webURL.absoluteString
        if path.hasPrefix("/") { return URL(string: site + path) }
        return URL(string: site + "/uploads/" + path)
    }

    enum AddressError: Error, Equatable {
        case empty, insecure, invalid

        var message: String {
            switch self {
            case .empty: String(localized: "Enter the server's address.")
            case .insecure: String(localized: "The server must use HTTPS.")
            case .invalid: String(localized: "That doesn't look like a server address.")
            }
        }
    }

    static func parse(_ address: String) -> Result<Server, AddressError> {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return .failure(.empty) }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let components = URLComponents(string: candidate) else { return .failure(.invalid) }
        guard components.scheme == "https" else { return .failure(.insecure) }
        guard let host = components.host, !host.isEmpty, !host.hasPrefix("."), !host.hasSuffix("."),
              host.contains(".") || host == "localhost",
              host.allSatisfy({ $0.isLetter || $0.isNumber || $0 == "." || $0 == "-" })
        else { return .failure(.invalid) }
        if let port = components.port, port != 443 {
            return .success(Server(host: "\(host):\(port)"))
        }
        return .success(Server(host: host))
    }

    private static let key = "settings.server"

    static var lastActive: Server {
        guard let data = UserDefaults.standard.data(forKey: key),
              let server = try? JSONDecoder().decode(Server.self, from: data),
              server.hasValidHost
        else { return .official }
        return server
    }

    static func saveActive(_ server: Server) {
        if server.isOfficial {
            UserDefaults.standard.removeObject(forKey: key)
        } else {
            if let data = try? JSONEncoder().encode(server) {
                UserDefaults.standard.set(data, forKey: key)
            }
            var servers = knownByHost
            servers[server.host] = server
            storeKnown(servers)
        }
    }

    private static let knownKey = "settings.servers"

    static var known: [Server] {
        knownByHost.values.sorted { $0.host < $1.host }
    }

    static func remembered(_ host: String) -> Server? {
        knownByHost[host]
    }

    static func forget(_ server: Server) {
        guard !server.isOfficial else { return }
        var servers = knownByHost
        servers[server.host] = nil
        storeKnown(servers)
        server.storage.erase()
    }

    private static var knownByHost: [String: Server] {
        guard let data = UserDefaults.standard.data(forKey: knownKey),
              let servers = try? JSONDecoder().decode([String: Server].self, from: data)
        else { return [:] }
        return servers.filter { $0.value.hasValidHost }
    }

    private var hasValidHost: Bool {
        guard case .success = Self.parse(host) else { return false }
        return true
    }

    private static func storeKnown(_ servers: [String: Server]) {
        guard let data = try? JSONEncoder().encode(servers) else { return }
        UserDefaults.standard.set(data, forKey: knownKey)
    }
}
