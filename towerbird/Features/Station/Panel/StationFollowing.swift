import Observation

@MainActor
@Observable
final class StationFollowing {
    enum Watch: Hashable {
        case unknown, loading, failed
        case known(isWatched: Bool)
    }

    let target: StationTarget
    private(set) var watch = Watch.unknown
    var isAddingToList = false
    var isAddingToListOnCard = false

    @ObservationIgnored private var account: String?
    @ObservationIgnored private var isTogglingWatch = false
    @ObservationIgnored private var toggleCount = 0

    init(target: StationTarget) {
        self.target = target
    }

    func load(service: TowerbirdService, account: String?) async {
        if account != self.account {
            self.account = account
            watch = .unknown
        }
        guard watch == .unknown else { return }
        try? await fetch(service: service)
    }

    func retry(service: TowerbirdService) async throws {
        guard watch == .failed else { return }
        try await fetch(service: service)
    }

    func refresh(service: TowerbirdService, signedIn: Bool) async {
        guard signedIn, watch != .unknown, watch != .loading else { return }
        try? await fetch(service: service)
    }

    func toggleWatch(service: TowerbirdService) async throws {
        guard case let .known(isWatched) = watch, !isTogglingWatch else { return }
        isTogglingWatch = true
        toggleCount += 1
        defer { isTogglingWatch = false }
        watch = .known(isWatched: !isWatched)
        do {
            try await service.setWatching(!isWatched, for: target)
        } catch {
            watch = .known(isWatched: isWatched)
            throw error
        }
    }

    private func fetch(service: TowerbirdService) async throws {
        guard !isTogglingWatch else { return }
        let togglesBefore = toggleCount
        let account = account
        let previous = watch
        watch = .loading
        do {
            let watched = try await service.isWatching(target)
            guard toggleCount == togglesBefore, account == self.account else { return }
            watch = .known(isWatched: watched)
        } catch {
            guard toggleCount == togglesBefore, account == self.account, watch == .loading else { return }
            if error is CancellationError {
                watch = previous
                return
            }
            watch = .failed
            throw error
        }
    }
}
