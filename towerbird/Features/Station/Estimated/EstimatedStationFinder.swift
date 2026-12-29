import Foundation
import os

@MainActor
struct EstimatedStationFinder {
    struct Found {
        let siteID: Int
        let record: EstimatedStationModel.Record
    }

    private static let pointBoxMeters = 4_000.0
    private static let searchBoxMeters = 20_000.0
    private static let maxReplacements = 5

    let records: RecordCache
    let known: EstimatedSite?
    let before: EstimatedPoint?
    let refresh: Bool

    func find(_ id: Int) async throws -> Found {
        guard let answer = try await answer(for: id) else { return try await moved(id, to: lookalikes()) }
        if answer.status == .replaced { return try await moved(id, to: successors(of: answer)) }
        guard let site = site(answer) else { return try await moved(id, to: lookalikes()) }
        return try await found(site)
    }

    private func answer(for id: Int) async throws -> ObservedSiteRecord? {
        if refresh { records.observedSites.remove(id) }
        return try await records.observedSites.value(for: id)
    }

    // Only its measurers and editors get a site that isn't public
    private func site(_ answer: ObservedSiteRecord) -> EstimatedSite? {
        let wasMine = before?.sites.contains { $0.id == answer.id && $0.isMine } ?? false
        return answer.site(isMine: !answer.isPublic || wasMine)
    }

    private func moved(_ id: Int, to sites: [EstimatedSite]) async throws -> Found {
        let stations = sites.estimatedPoints().flatMap(\.stations)
        guard let station = stations.first else { return Found(siteID: id, record: .gone) }
        guard stations.count == 1 else { return Found(siteID: id, record: .split(stations, before: before)) }
        return try await found(station.named)
    }

    private func found(_ site: EstimatedSite) async throws -> Found {
        let nearby = try await sitesAround(site)
        var site = site
        if nearby.contains(where: { $0.id == site.id && $0.isMine }) { site.isMine = true }
        guard let point = ([site] + nearby).uniqued(by: \.id).point(ofSite: site.id), let station = point.station(ofSite: site.id) else {
            return Found(siteID: site.id, record: .gone)
        }
        return Found(siteID: site.id, record: .shown(point, station))
    }

    private func sitesAround(_ site: EstimatedSite) async throws -> [EstimatedSite] {
        let isInPlace = before?.sites.contains { $0.id == site.id && $0.coordinate.isSame(as: site.coordinate) } ?? false
        let shown = isInPlace ? before?.sites ?? [] : []
        if isInPlace, !refresh { return shown }
        do {
            return try await sites(near: SitesNearby(around: site.coordinate, meters: Self.pointBoxMeters))
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            Logger.map.error("Sites around an estimated one not loaded: \(error.localizedDescription)")
            return shown
        }
    }

    // Replaced sites are never public, so others find the new one by operator and number
    private func lookalikes() async throws -> [EstimatedSite] {
        guard let known else { return [] }
        let query = SitesNearby(around: known.coordinate, meters: Self.searchBoxMeters, operatorID: known.operatorId)
        return try await sites(near: query).filter { $0.id != known.id && $0.operatorId == known.operatorId && $0.node == known.node }
    }

    private func successors(of replaced: ObservedSiteRecord) async throws -> [EstimatedSite] {
        var asked: Set<Int> = [replaced.id]
        var live: [EstimatedSite] = []
        var next = replaced.replacedByObservedSiteIds ?? []
        for _ in 0..<Self.maxReplacements where !next.isEmpty {
            var later: [Int] = []
            for id in next where asked.insert(id).inserted {
                guard let successor = try await answer(for: id) else { continue }
                if successor.status == .replaced {
                    later += successor.replacedByObservedSiteIds ?? []
                } else if let site = site(successor) {
                    live.append(site)
                }
            }
            next = later
        }
        return live
    }

    private func sites(near query: SitesNearby) async throws -> [EstimatedSite] {
        if refresh { records.sitesNearby.remove(query) }
        return try await records.sitesNearby.value(for: query)
    }
}
