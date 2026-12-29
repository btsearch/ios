import CoreLocation
import Foundation

extension TowerbirdService {
    // A 404 means the site has no report, so no antennas rather than a failure
    func emfAntennas(siteID: String, latitude: Double, longitude: Double) async throws -> EMFAntennaReport {
        var query: [URLQueryItem] = []
        query.add("siteId", siteID)
        query.add(CLLocationCoordinate2D(latitude: latitude, longitude: longitude))
        do {
            return try await api.data(Endpoint(.get, "/emf/antennas", query: query))
        } catch APIError.http(status: 404, code: _, message: _) {
            return EMFAntennaReport(report: nil, antennas: [])
        }
    }

    // The server parses the PDF on first read, and answers 429 past 15 uncached reads in 5 minutes
    func emfAntennaTable(for target: StationTarget, reportURL: String) async throws -> EMFAntennaReport {
        try await api.data(Endpoint(.get, "/emf/antennas", query: [
            target.queryItem,
            URLQueryItem(name: "reportUrl", value: reportURL)
        ], wait: .slowRead))
    }

    func emfReports(for target: StationTarget) async throws -> [EMFReport] {
        try await api.page(Endpoint(.get, "/emf/reports", query: [target.queryItem]), as: EMFReport.self).data
    }
}

private extension StationTarget {
    var queryItem: URLQueryItem {
        switch self {
        case let .database(id): URLQueryItem(name: "stationId", value: String(id))
        case let .register(id): URLQueryItem(name: "officialSiteId", value: String(id))
        case .estimated: preconditionFailure("An estimated station has no EMF reports")
        }
    }
}
