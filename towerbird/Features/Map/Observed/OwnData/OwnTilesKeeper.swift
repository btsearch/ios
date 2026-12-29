import Foundation
import MapLibre
import Observation
import os

@MainActor
@Observable
final class OwnTilesKeeper {
    typealias Lease = @MainActor (_ rejecting: String?) async -> AuthorizationLease?
    typealias CacheClearing = @MainActor (_ done: @escaping @MainActor @Sendable () -> Void) -> Void

    private(set) var isReady = false
    private(set) var reloads = 0
    private(set) var lacksToken = false

    @ObservationIgnored var onRefused: (() -> Void)?
    @ObservationIgnored private let api: URL
    @ObservationIgnored private let grant: OwnTilesAuthorization
    @ObservationIgnored private let lease: Lease
    @ObservationIgnored private let clearCache: CacheClearing
    @ObservationIgnored private let retryDelay: Duration
    @ObservationIgnored private var keeping: Task<Void, Never>?
    @ObservationIgnored private var isWanted = false
    @ObservationIgnored private var pendingClears = 0
    @ObservationIgnored private var lastRenewal: Date?
    @ObservationIgnored private var renewedAfterRejection: String?

    static let leaseAttempts = 3
    private nonisolated static let leastRenewalGap: TimeInterval = 60
    private nonisolated static let shortestWait: TimeInterval = 5

    init(
        api: URL,
        grant: OwnTilesAuthorization = MapNetwork.ownTiles,
        retryDelay: Duration = .seconds(5),
        clearCache: @escaping CacheClearing = OwnTilesKeeper.clearAmbientCache,
        lease: @escaping Lease
    ) {
        self.api = api
        self.grant = grant
        self.retryDelay = retryDelay
        self.clearCache = clearCache
        self.lease = lease
    }

    convenience init(auth: AuthManager, api: URL, grant: OwnTilesAuthorization = MapNetwork.ownTiles) {
        self.init(api: api, grant: grant) { [weak auth] rejected in
            await auth?.authorizationLease(for: api, rejecting: rejected)
        }
    }

    func keep(_ needed: Bool) {
        isWanted = needed
        if needed {
            start()
        } else {
            stop()
        }
    }

    func accountDidChange() {
        stop()
        if lacksToken { lacksToken = false }
        pendingClears += 1
        clearCache { [weak self] in
            guard let self else { return }
            pendingClears -= 1
            reloads += 1
            if isWanted { start() }
        }
    }

    func retry() {
        guard lacksToken else { return }
        lacksToken = false
        if isWanted { start() }
    }

    func tileWasRefused(_ refusal: OwnTileRefusal) {
        switch grant.verdict(on: refusal) {
        case let .expired(sent): tileWasUnauthorized(sentAuthorization: sent)
        case .refused: giveUp()
        case nil: break
        }
    }

    private func tileWasUnauthorized(sentAuthorization sent: String) {
        guard keeping != nil else { return }
        if sent == renewedAfterRejection {
            giveUp()
            return
        }
        let now = Date.now
        guard Self.mayRenew(after: lastRenewal, now: now) else { return }
        lastRenewal = now
        keeping?.cancel()
        keeping = Task { [weak self] in await self?.keepFresh(rejecting: sent) }
    }

    nonisolated static func mayRenew(after lastRenewal: Date?, now: Date) -> Bool {
        guard let lastRenewal else { return true }
        return now.timeIntervalSince(lastRenewal) >= leastRenewalGap
    }

    nonisolated static func renewalWait(until expiresAt: Date, now: Date) -> Duration {
        .seconds(max(expiresAt.timeIntervalSince(now) - OAuthTokens.freshMargin + 1, shortestWait))
    }

    static func clearAmbientCache(_ done: @escaping @MainActor @Sendable () -> Void) {
        MLNOfflineStorage.shared.clearAmbientCache { error in
            if let error { Logger.map.error("Map tile cache not cleared: \(error.localizedDescription)") }
            Task { @MainActor in done() }
        }
    }

    private func start() {
        guard keeping == nil, pendingClears == 0, !lacksToken else { return }
        keeping = Task { [weak self] in await self?.keepFresh(rejecting: nil) }
    }

    private func stop() {
        keeping?.cancel()
        keeping = nil
        lastRenewal = nil
        renewedAfterRejection = nil
        grant.revoke()
        if isReady { isReady = false }
    }

    private func giveUp() {
        stop()
        onRefused?()
    }

    private func keepFresh(rejecting rejected: String?) async {
        var rejected = rejected
        var failures = 0
        while !Task.isCancelled {
            let lease = await lease(rejected)
            guard !Task.isCancelled else { return }
            guard let lease else {
                failures += 1
                if failures >= Self.leaseAttempts {
                    stop()
                    lacksToken = true
                    return
                }
                try? await Task.sleep(for: retryDelay)
                continue
            }
            failures = 0
            grant.allow(lease.authorization, under: api)
            renewedAfterRejection = rejected == nil ? nil : lease.authorization
            if !isReady { isReady = true }
            if rejected != nil {
                rejected = nil
                reloads += 1
            }
            try? await Task.sleep(for: Self.renewalWait(until: lease.expiresAt, now: .now))
        }
    }
}
