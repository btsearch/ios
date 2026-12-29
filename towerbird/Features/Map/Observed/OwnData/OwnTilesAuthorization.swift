import Foundation
import Synchronization

struct OwnTileRefusal: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case unauthorized, forbidden
    }

    let status: Status
    let url: URL
    let sentAuthorization: String?

    init(_ status: Status, url: URL, sentAuthorization: String?) {
        self.status = status
        self.url = url
        self.sentAuthorization = sentAuthorization
    }
}

enum OwnTileVerdict: Equatable {
    case expired(sentAuthorization: String)
    case refused
}

final class OwnTilesAuthorization: Sendable {
    private struct Grant: Sendable {
        let prefixes: [String]
        let authorization: String
    }

    private struct State: Sendable {
        var grant: Grant?
        var sent: [String: String] = [:]
    }

    private static let sentLimit = 512

    private let state = Mutex(State())

    var current: String? {
        state.withLock { $0.grant?.authorization }
    }

    func allow(_ authorization: String, under api: URL) {
        var base = api.absoluteString
        if !base.hasSuffix("/") { base += "/" }
        let next = Grant(prefixes: ObservedTiles.ownPaths.map { base + $0 }, authorization: authorization)
        state.withLock { $0.grant = next }
    }

    func revoke() {
        state.withLock { $0.grant = nil }
    }

    func authorization(for url: URL) -> String? {
        let address = url.absoluteString
        return state.withLock { Self.authorization(for: address, in: $0.grant) }
    }

    func authorize(_ url: URL) -> String? {
        let address = url.absoluteString
        return state.withLock { state in
            guard let authorization = Self.authorization(for: address, in: state.grant) else { return nil }
            if state.sent.count >= Self.sentLimit { state.sent.removeAll() }
            state.sent[address] = authorization
            return authorization
        }
    }

    func verdict(on refusal: OwnTileRefusal) -> OwnTileVerdict? {
        let address = refusal.url.absoluteString
        return state.withLock { state in
            guard let grant = state.grant else { return nil }
            switch refusal.status {
            case .unauthorized:
                if let sent = refusal.sentAuthorization { return sent == grant.authorization ? .expired(sentAuthorization: sent) : nil }
                return Self.authorization(for: address, in: grant) == nil ? .refused : nil
            case .forbidden:
                return refusal.sentAuthorization == grant.authorization ? .refused : nil
            }
        }
    }

    func takeSent(for url: URL) -> String? {
        let address = url.absoluteString
        return state.withLock { $0.sent.removeValue(forKey: address) }
    }

    private static func authorization(for address: String, in grant: Grant?) -> String? {
        guard let grant, grant.prefixes.contains(where: address.hasPrefix) else { return nil }
        return grant.authorization
    }
}
