import Foundation
import os

enum CoveragePlace: Hashable, Codable, Sendable {
    case station(id: Int, locationID: Int)
    case estimatedSite(id: Int, isMine: Bool)

    var siteID: Int? {
        guard case let .estimatedSite(id, _) = self else { return nil }
        return id
    }

    var isMine: Bool {
        guard case let .estimatedSite(_, isMine) = self else { return false }
        return isMine
    }
}

extension CoveragePlace {
    init(_ station: EstimatedStation) {
        self = .estimatedSite(id: station.id, isMine: station.isMine)
    }
}

struct CoverageChoice: Equatable, Codable, Sendable {
    var place: CoveragePlace
    var band: BandLabel.Key?
    var cellID: Int?
    var metric = CoverageMetric.level
}

extension CoverageChoice {
    static func load(forKey key: String) -> CoverageChoice? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        do {
            return try JSONDecoder().decode(CoverageChoice.self, from: data)
        } catch {
            Logger.map.error("Saved coverage unreadable: \(error.localizedDescription)")
            return nil
        }
    }

    static func save(_ choice: CoverageChoice?, forKey key: String) {
        do {
            let data = try choice.map { try JSONEncoder().encode($0) }
            UserDefaults.standard.set(data, forKey: key)
        } catch {
            Logger.map.error("Coverage not saved: \(error.localizedDescription)")
        }
    }
}
