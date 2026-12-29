import CoreLocation
import Foundation
import Observation

enum ListChange {
    case items(listID: String)
    case deleted(listID: String)
}

@MainActor
@Observable
final class ListsStore {
    static let maxNameLength = 100
    private static let maxConsistentFetches = 3
    private static let maxSiteFetches = 4

    private(set) var all: [UserList]?
    private(set) var entries: [String: [ListEntry]] = [:]
    private(set) var itemIDs: [String: ListItemIDs] = [:]
    private(set) var revision = 0
    private var memberships: [StationTarget: Set<String>] = [:]

    @ObservationIgnored private var observers: [@MainActor (ListChange) -> Void] = []
    @ObservationIgnored private var loadedRevision: Int?
    @ObservationIgnored private var staleEntries: Set<String> = []
    @ObservationIgnored private var itemsChangedAt: [String: Int] = [:]
    @ObservationIgnored private var resetAt = 0

    private let service: TowerbirdService
    private let records: RecordCache
    private let auth: AuthManager

    init(service: TowerbirdService, records: RecordCache, auth: AuthManager) {
        self.service = service
        self.records = records
        self.auth = auth
        auth.observeAccount { [weak self] _ in self?.reset() }
    }

    func observeChanges(_ observer: @escaping @MainActor (ListChange) -> Void) {
        observers.append(observer)
    }

    var canCreate: Bool {
        guard let limit = auth.me?.limits?.lists else { return true }
        return (all?.count ?? 0) < limit
    }

    func list(_ id: String) -> UserList? {
        all?.first { $0.id == id }
    }

    func hasMembership(of target: StationTarget) -> Bool {
        memberships[target] != nil
    }

    func isListed(_ target: StationTarget) -> Bool {
        memberships[target]?.isEmpty == false
    }

    func contains(_ target: StationTarget, inList id: String) -> Bool {
        memberships[target]?.contains(id) == true
    }

    func needsEntries(of id: String) -> Bool {
        entries[id] == nil || staleEntries.contains(id)
    }

    func knownCoordinates(of id: String) -> [CLLocationCoordinate2D]? {
        needsEntries(of: id) ? nil : entries[id]?.compactMap(\.coordinate)
    }

    func loadLists() async throws {
        let (loaded, started) = try await fetchConsistently(isUnchanged: { $0 == revision }) { try await service.myLists() }
        all = loaded
        loadedRevision = started
    }

    func loadListsIfStale() async throws {
        guard all == nil || loadedRevision != revision else { return }
        try await loadLists()
    }

    func loadMembership(of target: StationTarget) async throws {
        let (containing, _) = try await fetchConsistently(isUnchanged: { $0 == revision }) { try await service.myLists(containing: target) }
        memberships[target] = Set(containing.map(\.id))
    }

    func prefetchMembership(of target: StationTarget) async {
        guard memberships[target] == nil else { return }
        try? await loadMembership(of: target)
    }

    func loadItemIDs(of id: String) async throws {
        let (items, _) = try await fetchConsistently(isUnchanged: { itemsUnchanged(in: id, since: $0) }) {
            try await ListItemIDs(service.list(id).items)
        }
        itemIDs[id] = items
    }

    func loadEntries(of id: String) async throws {
        let ((items, loaded), _) = try await fetchConsistently(isUnchanged: { itemsUnchanged(in: id, since: $0) }) {
            async let stations = service.listStations(listID: id)
            async let listedSites = service.listOfficialSites(listID: id)
            let items = try await ListItemIDs(service.list(id).items)
            let sites = try await registerSites(Array(items.sites), listed: listedSites)
            return (items, try await stations.map(ListEntry.database) + sites.map(ListEntry.register))
        }
        itemIDs[id] = items
        entries[id] = loaded
        staleEntries.remove(id)
    }

    func create(name: String, isPublic: Bool, notifications: Bool, containing target: StationTarget?) async throws {
        let created = try await service.createList(
            name: name.trimmingCharacters(in: .whitespaces),
            isPublic: isPublic,
            notifications: notifications,
            containing: target
        )
        all = (all ?? []) + [created]
        if let target { memberships[target, default: []].insert(created.id) }
        revision &+= 1
    }

    func delete(_ doomed: [UserList]) async throws {
        let previous = all
        let doomedIDs = Set(doomed.map(\.id))
        all?.removeAll { doomedIDs.contains($0.id) }
        var deleted: Set<String> = []
        do {
            for list in doomed {
                try await service.deleteList(list.id)
                deleted.insert(list.id)
                forget(list.id)
            }
        } catch {
            all = previous?.filter { !deleted.contains($0.id) }
            throw error
        }
    }

    func setListed(_ listed: Bool, for target: StationTarget, inList id: String) async throws {
        try await service.setListed(listed, for: target, inList: id)
        if listed {
            memberships[target, default: []].insert(id)
            itemIDs[id]?.insert(target)
        } else {
            memberships[target]?.remove(id)
            itemIDs[id]?.remove(target)
        }
        staleEntries.insert(id)
        itemsChanged(inList: id)
    }

    func remove(_ targets: [StationTarget], fromList id: String) async throws {
        let previous = entries[id]
        entries[id]?.removeAll { targets.contains($0.id) }
        do {
            try await service.removeItems(targets, fromList: id)
        } catch {
            entries[id] = previous
            throw error
        }
        for target in targets {
            memberships[target]?.remove(id)
            itemIDs[id]?.remove(target)
        }
        itemsChanged(inList: id)
    }

    func setNotifications(_ enabled: Bool, forList id: String) async throws {
        let previous = list(id)?.notificationsEnabled
        setNotificationsFlag(enabled, forList: id)
        do {
            try await service.setListNotifications(id, enabled: enabled)
        } catch {
            setNotificationsFlag(previous, forList: id)
            throw error
        }
        bumpRevisionKeepingListsFresh()
    }

    private func reset() {
        all = nil
        entries = [:]
        itemIDs = [:]
        memberships = [:]
        loadedRevision = nil
        staleEntries = []
        itemsChangedAt = [:]
        revision &+= 1
        resetAt = revision
    }

    private func fetchConsistently<Value>(isUnchanged: (_ startedAt: Int) -> Bool, _ fetch: () async throws -> Value) async throws -> (Value, startedAt: Int) {
        var attempts = 0
        while true {
            let started = revision
            let value = try await fetch()
            attempts += 1
            if isUnchanged(started) || attempts == Self.maxConsistentFetches { return (value, started) }
        }
    }

    private func setNotificationsFlag(_ enabled: Bool?, forList id: String) {
        guard let index = all?.firstIndex(where: { $0.id == id }) else { return }
        all?[index].notificationsEnabled = enabled
    }

    private func bumpRevisionKeepingListsFresh() {
        let wasFresh = loadedRevision == revision
        revision &+= 1
        if wasFresh { loadedRevision = revision }
    }

    private func itemsChanged(inList id: String) {
        revision &+= 1
        itemsChangedAt[id] = revision
        for observer in observers { observer(.items(listID: id)) }
    }

    private func itemsUnchanged(in id: String, since started: Int) -> Bool {
        max(resetAt, itemsChangedAt[id] ?? 0) <= started
    }

    private func forget(_ id: String) {
        entries[id] = nil
        itemIDs[id] = nil
        staleEntries.remove(id)
        memberships = memberships.mapValues { $0.subtracting([id]) }
        bumpRevisionKeepingListsFresh()
        itemsChangedAt[id] = revision
        for observer in observers { observer(.deleted(listID: id)) }
    }

    private func registerSites(_ ids: [Int], listed: [OfficialSite]) async throws -> [OfficialSite] {
        let records = self.records
        for site in listed { records.store(site) }
        let listedByID = Dictionary(listed.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let missing = ids.filter { listedByID[$0] == nil }
        let fetched = try await withThrowingTaskGroup(of: OfficialSite.self) { group in
            var queue = missing.makeIterator()
            for _ in 0..<Self.maxSiteFetches {
                guard let id = queue.next() else { break }
                group.addTask { try await records.officialSites.value(for: id) }
            }
            var sites: [OfficialSite] = []
            for try await site in group {
                sites.append(site)
                if let id = queue.next() {
                    group.addTask { try await records.officialSites.value(for: id) }
                }
            }
            return sites
        }
        return ids.compactMap { listedByID[$0] } + fetched
    }
}
