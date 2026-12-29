import Foundation
import Observation
import os

@MainActor
@Observable
final class MicrowaveLinkStore {
    struct Query: Hashable {
        let listID: String?
        let licenseeIDs: Set<Int>
        let createdAfter: String?
        let limit: Int
    }

    struct Request {
        let visible: BBox
        let query: Query
    }

    struct Answer {
        let groups: [MicrowaveLinkGroup]
        let licensees: [Licensee]
    }

    private(set) var groups: [MicrowaveLinkGroup] = [] {
        didSet { revision &+= 1 }
    }
    private(set) var revision = 0

    private(set) var licensees: [Licensee] = []
    private var allLicensees: [Licensee]? {
        didSet { sortLicensees() }
    }
    private var linkLicensees: [Licensee] = [] {
        didSet { sortLicensees() }
    }

    var errorMessage: String? { loader.error?.localizedDescription }
    var isTruncated: Bool { loader.shown.map { ($0.total ?? 0) > $0.rows } ?? false }
    var drawn: Revised<[MicrowaveLinkGroup]> { Revised(groups, revision: revision) }

    private let catalog: Catalog
    private let service: TowerbirdService
    private let disk: DiskCache
    @ObservationIgnored private let loader: AreaLoader<Query, Answer>
    @ObservationIgnored private var licenseesTask: Task<Void, Never>?

    private static let licenseesFile = "licensees"
    private static let licenseesLifetime: TimeInterval = 6 * 3600

    init(service: TowerbirdService, catalog: Catalog, server: Server) {
        self.service = service
        self.catalog = catalog
        disk = DiskCache(server.storage, .microwaveLinks)
        loader = AreaLoader(limit: { min($0.limit, TowerbirdService.maxMicrowaveLinks) }) { box, query in
            let page = try await service.microwaveLinks(bbox: box, licenseeIDs: query.licenseeIDs, createdAfter: query.createdAfter, limit: query.limit, listID: query.listID)
            let links = page.data
            let linkedLicensees = links.compactMap(\.licensee)
            let licensees = Dictionary(linkedLicensees.map { ($0.id, $0) }, uniquingKeysWith: { _, last in last })
            let brands = Self.brands(of: Set(linkedLicensees), catalog: catalog)
            let groups = await Task.detached(priority: .userInitiated) {
                MicrowaveLinkGroup.groups(from: links) { $0.flatMap { brands[$0] } }
            }.value
            return .init(answer: Answer(groups: groups, licensees: Array(licensees.values)), rows: links.count, total: page.paging?.total)
        }
        loader.onShow = { [weak self] loaded in self?.show(loaded) }
    }

    func update(_ request: Request?, after delay: Duration) {
        guard let request else {
            loader.clear()
            if !groups.isEmpty { groups = [] }
            return
        }
        loader.load(request.visible, query: request.query, after: delay)
    }

    func groups(containing ids: [Int]) async throws -> [MicrowaveLinkGroup] {
        let loaded = groups.containing(linkIDs: ids)
        guard loaded.isEmpty, let id = ids.first else { return loaded }
        let links = try await service.microwaveLinkGroup(containing: id)
        let fetched = MicrowaveLinkGroup.groups(from: links) { catalog.brand(forLicensee: $0) }
        return fetched.first { $0.contains(linkID: id) }.map { [$0] } ?? []
    }

    private static func brands(of licensees: Set<Licensee>, catalog: Catalog) -> [Licensee: OperatorBrand] {
        licensees.reduce(into: [:]) { $0[$1] = catalog.brand(forLicensee: $1) }
    }

    func invalidateList(_ id: String) {
        loader.forget { $0.listID == id }
    }

    func catalogDidChange() {
        loader.forget()
        sortLicensees()
    }

    func trimCache() {
        loader.trim()
    }

    func cancelAll() {
        loader.cancel()
        licenseesTask?.cancel()
    }

    private func show(_ loaded: AreaLoader<Query, Answer>.Areas.Loaded) {
        let answer = loaded.answer
        let query = loaded.key.query
        if allLicensees == nil, query.licenseeIDs.isEmpty, query.listID == nil, Set(answer.licensees) != Set(linkLicensees) {
            linkLicensees = answer.licensees
        }
        guard !groups.drawsLike(answer.groups) else { return }
        groups = answer.groups
    }

    func loadLicensees() {
        guard licenseesTask == nil else { return }
        if allLicensees == nil { allLicensees = Self.decodedLicensees(disk.read(Self.licenseesFile)) }
        guard allLicensees == nil || disk.isStale(Self.licenseesFile, maxAge: Self.licenseesLifetime) else { return }
        licenseesTask = Task { [weak self] in
            guard let self else { return }
            defer { licenseesTask = nil }
            do {
                let list = try await service.microwaveLinkLicensees()
                guard !list.isEmpty, !Task.isCancelled else { return }
                allLicensees = list
                disk.write(try JSONEncoder().encode(list), as: Self.licenseesFile)
            } catch {
                Logger.map.error("Microwave link operators not refreshed: \(error.localizedDescription)")
            }
        }
    }

    private func sortLicensees() {
        let sorted = Self.ordered(allLicensees ?? linkLicensees) { catalog.operatorInfo($0.operatorId)?.sortPriority }
        if sorted != licensees { licensees = sorted }
    }

    private static func decodedLicensees(_ data: Data?) -> [Licensee]? {
        guard let data else { return nil }
        do {
            let list = try JSONDecoder().decode([Licensee].self, from: data)
            return list.isEmpty ? nil : list
        } catch {
            Logger.map.error("Cached microwave link operators unreadable: \(error.localizedDescription)")
            return nil
        }
    }
}

private extension MicrowaveLinkStore {
    static func ordered(_ licensees: [Licensee], priority: (Licensee) -> Int?) -> [Licensee] {
        licensees.sorted { lhs, rhs in
            switch (priority(lhs), priority(rhs)) {
            case let (left?, right?) where left != right: left < right
            case (.some, nil): true
            case (nil, .some): false
            default: lhs.name.localizedCompare(rhs.name) == .orderedAscending
            }
        }
    }
}
