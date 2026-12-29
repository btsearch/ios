import CoreLocation
import Foundation

enum HTTPMethod: String, Sendable {
    case get = "GET", post = "POST", put = "PUT", patch = "PATCH", delete = "DELETE"
}

struct Endpoint: Sendable {
    enum Auth: Sendable {
        case optional
        // Reading as a guest would bring back what the person hid or blocked
        case optionalButNeverDowngraded
        case required
        case guest

        func allowsGuest(after error: APIError) -> Bool {
            switch self {
            case .optional: true
            case .optionalButNeverDowngraded: error.endsSession
            case .required, .guest: false
            }
        }
    }

    enum Idempotency: Sendable {
        case freshKeyForPost
        case withoutKey
        case key(String)
    }

    enum Wait: Sendable {
        case standard
        case failFast
        case slowRead
        case upload

        var timeout: TimeInterval {
            switch self {
            case .standard, .failFast: 25
            case .slowRead: 55
            case .upload: 180
            }
        }
    }

    let method: HTTPMethod
    let path: String
    let query: [URLQueryItem]
    let body: Data?
    let contentType: String?
    var auth: Auth
    let idempotencyKey: String?
    let wait: Wait

    init(_ method: HTTPMethod = .get, _ path: String, query: [URLQueryItem] = [], body: Data? = nil, contentType: String? = nil, auth: Auth? = nil, idempotency: Idempotency = .freshKeyForPost, wait: Wait = .standard) {
        self.method = method
        self.path = path
        self.query = query
        self.body = body
        self.contentType = contentType
        self.auth = auth ?? (method == .get ? .optional : .required)
        self.wait = wait
        idempotencyKey = switch idempotency {
        case .freshKeyForPost: method == .post ? UUID().uuidString : nil
        case .withoutKey: nil
        case let .key(key): key
        }
    }

    static func json<Body: Encodable & Sendable>(_ method: HTTPMethod, _ path: String, query: [URLQueryItem] = [], body: Body, auth: Auth? = nil, idempotency: Idempotency = .freshKeyForPost) throws -> Endpoint {
        let data = try JSONEncoder().encode(body)
        return Endpoint(method, path, query: query, body: data, contentType: "application/json", auth: auth, idempotency: idempotency)
    }
}

extension Array where Element == URLQueryItem {
    mutating func add(_ name: String, _ value: String?) {
        guard let value, !value.isEmpty else { return }
        append(URLQueryItem(name: name, value: value))
    }

    mutating func add(_ coordinate: CLLocationCoordinate2D) {
        add("latitude", String(format: "%.6f", coordinate.latitude))
        add("longitude", String(format: "%.6f", coordinate.longitude))
    }

    mutating func add<S: Sequence>(_ name: String, list: S) where S.Element: CustomStringConvertible {
        add(name, list.map(\.description).joined(separator: ","))
    }
}
