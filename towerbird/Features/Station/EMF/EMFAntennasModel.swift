import Foundation
import Observation

@MainActor
@Observable
final class EMFAntennasModel {
    struct LabReport: Identifiable, Hashable {
        let url: String
        let measuredOn: Date
        let laboratoryName: String?
        var id: String { url }
    }

    enum Failure: Equatable {
        case limit(retryAfter: TimeInterval?)
        case unavailable, other
        case offline(String)
    }

    enum Content {
        case loading
        case failed(Failure)
        case empty
        case ready(AntennaTable)
    }

    enum ComparisonState: Equatable {
        case loading
        case failed(Failure, canRetry: Bool)
        case ready
    }

    private enum TableLoad {
        case loading
        case failed(Failure)
        case loaded(EMFAntennaReport)
    }

    let target: StationTarget
    let reports: [LabReport]
    let latestURL: String?
    private(set) var shownURL: String
    var isComparing = false
    var selectedDirection: Azimuth?
    private var tables: [String: TableLoad] = [:]
    @ObservationIgnored private var builtTable: (shownURL: String, olderURL: String?, table: AntennaTable)?

    init(target: StationTarget, reports: [EMFReport], shownURL: String) {
        self.target = target
        self.shownURL = shownURL
        self.reports = reports
            .filter { $0.opensAntennas }
            .compactMap { report in
                guard let day = APIDate.day(report.measuredOn) else { return nil }
                return LabReport(url: report.url, measuredOn: day, laboratoryName: report.laboratoryName?.nonBlankValue)
            }
            .sorted { $0.measuredOn > $1.measuredOn }
        latestURL = reports.latestMeasurement.flatMap { $0.opensAntennas ? $0.url : nil }
    }

    func isLatest(_ url: String) -> Bool { url == latestURL }

    var shownIndex: Int? { reports.firstIndex { $0.url == shownURL } }

    var olderReport: LabReport? {
        guard let index = shownIndex, reports.indices.contains(index + 1) else { return nil }
        return reports[index + 1]
    }

    var alternativeReport: LabReport? {
        if let olderReport { return olderReport }
        guard let index = shownIndex, index > 0 else { return nil }
        return reports[index - 1]
    }

    var comparisonURL: String? { isComparing ? olderReport?.url : nil }

    private var shownRead: EMFAntennaReport? {
        if case let .loaded(report) = tables[shownURL] { return report }
        return nil
    }

    var shownDate: Date? {
        shownIndex.map { reports[$0].measuredOn } ?? APIDate.day(shownRead?.report?.measuredOn)
    }

    var laboratoryName: String? {
        shownIndex.flatMap { reports[$0].laboratoryName } ?? shownRead?.report?.laboratoryName?.nonBlankValue
    }

    var content: Content {
        switch tables[shownURL] {
        case nil, .loading?:
            return .loading
        case let .failed(failure)?:
            return .failed(failure)
        case let .loaded(report)?:
            guard !report.antennas.isEmpty else { return .empty }
            return .ready(table(for: report.antennas))
        }
    }

    private func table(for antennas: [EMFAntennaReport.Antenna]) -> AntennaTable {
        let older = olderAntennas
        let olderURL = older == nil ? nil : comparisonURL
        if let builtTable, builtTable.shownURL == shownURL, builtTable.olderURL == olderURL { return builtTable.table }
        let table = AntennaTable(antennas: antennas, older: older)
        builtTable = (shownURL: shownURL, olderURL: olderURL, table: table)
        return table
    }

    private var olderAntennas: [EMFAntennaReport.Antenna]? {
        guard let url = comparisonURL, case let .loaded(report)? = tables[url], !report.antennas.isEmpty else { return nil }
        return report.antennas
    }

    var comparison: ComparisonState? {
        guard let url = comparisonURL, case .loaded = tables[shownURL] else { return nil }
        switch tables[url] {
        case nil, .loading?: return .loading
        case let .failed(failure)?: return .failed(failure, canRetry: true)
        case let .loaded(report)?: return report.antennas.isEmpty ? .failed(.other, canRetry: false) : .ready
        }
    }

    func showReport(_ url: String) {
        guard url != shownURL else { return }
        shownURL = url
        isComparing = false
        selectedDirection = nil
    }

    func load(_ url: String, records: RecordCache, force: Bool = false) async {
        if !force, case .loaded? = tables[url] { return }
        builtTable = nil
        let key = RecordCache.AntennaTableKey(target: target, reportURL: url)
        if force { records.antennaTables.remove(key) }
        if let cached = records.antennaTables.cachedValue(for: key) {
            tables[url] = .loaded(cached)
            return
        }
        tables[url] = .loading
        do {
            tables[url] = .loaded(try await records.antennaTables.value(for: key))
        } catch {
            guard !Task.isCancelled else { return }
            tables[url] = .failed(Self.failure(error))
        }
    }

    private static func failure(_ error: Error) -> Failure {
        switch error as? APIError {
        case let .rateLimited(retryAfter)?: .limit(retryAfter: retryAfter)
        case let .http(status, _, _)? where status == 503: .unavailable
        case let .transport(message)?: .offline(message)
        default: .other
        }
    }
}
