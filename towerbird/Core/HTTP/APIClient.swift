import Foundation
import Synchronization

extension URLSessionConfiguration {
    static func api(_ configuration: URLSessionConfiguration) -> URLSessionConfiguration {
        configuration.httpAdditionalHeaders = ["Accept": "application/json", "User-Agent": APIClient.userAgent]
        return configuration
    }
}

private struct ErrorBody: Decodable {
    struct Item: Decodable {
        let code: String
        let message: String?
        let details: [APIError.Detail]

        private enum CodingKeys: String, CodingKey {
            case code, message, details
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            code = try container.decode(String.self, forKey: .code)
            message = try container.decodeIfPresent(String.self, forKey: .message)
            details = (try? container.decodeIfPresent([APIError.Detail].self, forKey: .details)) ?? []
        }
    }
    let errors: [Item]
}

actor APIClient {
    private let server: Server

    private let session: URLSession
    private let failFastSession: URLSession
    private let uploadSession: URLSession
    private let decoder: JSONDecoder
    private let tokens: TokenStore
    private let maintenanceHandler = Mutex<(@Sendable () async -> Void)?>(nil)

    nonisolated func onMaintenance(_ handler: @escaping @Sendable () async -> Void) {
        maintenanceHandler.withLock { $0 = handler }
    }

    init(tokens: TokenStore, server: Server, configuration base: URLSessionConfiguration = .default) {
        self.tokens = tokens
        self.server = server
        decoder = .api(for: server)
        let configuration = URLSessionConfiguration.api(base)
        configuration.httpAdditionalHeaders?["Accept-Language"] = Self.acceptLanguage
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.timeoutIntervalForRequest = Endpoint.Wait.standard.timeout
        configuration.waitsForConnectivity = true
        // Only the resource timeout runs while waiting for a connection, and it defaults to 7 days
        configuration.timeoutIntervalForResource = Endpoint.Wait.slowRead.timeout + 5
        session = URLSession(configuration: configuration)
        // URLSession copies the configuration, so this only affects the sessions made after it
        configuration.waitsForConnectivity = false
        failFastSession = URLSession(configuration: configuration)
        configuration.waitsForConnectivity = true
        configuration.timeoutIntervalForResource = Endpoint.Wait.upload.timeout
        uploadSession = URLSession(configuration: configuration)
    }

    nonisolated func data<T: Decodable & Sendable>(_ endpoint: Endpoint, as type: T.Type = T.self) async throws -> T {
        let data = try await perform(endpoint).data
        return try decode(Envelope<T>.self, from: data).data
    }

    nonisolated func polled<T: Decodable & Sendable>(_ endpoint: Endpoint, as type: T.Type = T.self) async throws -> (value: T, retryAfter: TimeInterval?) {
        let (data, response) = try await perform(endpoint)
        return (try decode(Envelope<T>.self, from: data).data, Self.retryAfter(response))
    }

    private nonisolated func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw APIError.decoding(String(describing: error))
        }
    }

    private static func retryAfter(_ response: HTTPURLResponse) -> TimeInterval? {
        (response.value(forHTTPHeaderField: "X-Retry-After") ?? response.value(forHTTPHeaderField: "Retry-After")).flatMap(TimeInterval.init)
    }

    nonisolated func page<T: Decodable & Sendable>(_ endpoint: Endpoint, as type: T.Type = T.self) async throws -> Page<T> {
        let data = try await perform(endpoint).data
        return try decode(Page<T>.self, from: data)
    }

    func send(_ endpoint: Endpoint) async throws {
        _ = try await perform(endpoint)
    }

    func raw(_ endpoint: Endpoint) async throws -> Data {
        try await perform(endpoint).data
    }

    func prepared(_ endpoint: Endpoint) async throws -> (request: URLRequest, sentToken: String?) {
        var request = try makeRequest(endpoint)
        guard endpoint.auth != .guest else { return (request, nil) }
        let token: String?
        do {
            token = try await tokens.accessToken()
        } catch let error as APIError where endpoint.auth.allowsGuest(after: error) {
            token = nil
        }
        if let token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            return (request, token)
        }
        if endpoint.auth == .required { throw APIError.unauthorized(host: server.host) }
        return (request, nil)
    }

    private func perform(_ endpoint: Endpoint, allowRefresh: Bool = true) async throws -> (data: Data, response: HTTPURLResponse) {
        let (request, sentToken) = try await prepared(endpoint)

        let data: Data
        let response: URLResponse
        do {
            let urlSession = switch endpoint.wait {
            case .upload: uploadSession
            case .failFast: failFastSession
            case .standard, .slowRead: session
            }
            (data, response) = try await urlSession.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw CancellationError()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw APIError.transport(error.localizedDescription)
        }

        guard let http = response as? HTTPURLResponse else { throw APIError.transport(String(localized: "No response from \(server.host).")) }
        if (200..<300).contains(http.statusCode) { return (data, http) }

        let errorItem = (try? decoder.decode(ErrorBody.self, from: data))?.errors.first
        switch http.statusCode {
        case 401 where allowRefresh && sentToken != nil:
            do {
                try await tokens.refresh(rejecting: sentToken)
            } catch let error as APIError {
                if endpoint.auth.allowsGuest(after: error) {
                    var guest = endpoint
                    guest.auth = .guest
                    return try await perform(guest, allowRefresh: false)
                }
                throw error.endsSession ? APIError.unauthorized(host: server.host) : error
            }
            return try await perform(endpoint, allowRefresh: false)
        case 401:
            throw APIError.unauthorized(host: server.host)
        case 429:
            throw APIError.rateLimited(retryAfter: Self.retryAfter(http))
        case 503 where errorItem?.code == "MAINTENANCE_MODE":
            if let handler = maintenanceHandler.withLock({ $0 }) { Task { await handler() } }
            throw APIError.maintenance(host: server.host)
        default:
            throw APIError.http(status: http.statusCode, code: errorItem?.code, message: APIError.Message(text: errorItem?.message, details: errorItem?.details ?? [], host: server.host))
        }
    }

    private func makeRequest(_ endpoint: Endpoint) throws -> URLRequest {
        let url = server.apiURL.appending(path: endpoint.path)
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw APIError.transport(String(localized: "Invalid address."))
        }
        if !endpoint.query.isEmpty { components.queryItems = endpoint.query }
        guard let finalURL = components.url else { throw APIError.transport(String(localized: "Invalid address.")) }
        var request = URLRequest(url: finalURL)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        if let contentType = endpoint.contentType {
            request.setValue(contentType, forHTTPHeaderField: "Content-Type")
        }
        if let key = endpoint.idempotencyKey {
            request.setValue(key, forHTTPHeaderField: "X-Idempotency-Key")
        }
        request.timeoutInterval = endpoint.wait.timeout
        return request
    }

    static let acceptLanguage: String = {
        let preferred = Locale.preferredLanguages.prefix(3)
        let languages = preferred.isEmpty ? ["pl-PL", "en"] : Array(preferred)
        return languages.enumerated().map { index, tag in index == 0 ? tag : "\(tag);q=\(String(format: "%.1f", 1 - Double(index) * 0.2))" }.joined(separator: ", ")
    }()

    static let userAgent = "towerbird/\(Bundle.main.version) (iOS; +https://towerbird.app)"
}
