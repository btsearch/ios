import Foundation

struct EMFReport: Decodable, Identifiable, Hashable, Sendable {
    enum Kind: String, Hashable, Sendable, OpenEnum {
        case measurement, filing, other
    }

    let kind: Kind?
    let url: String
    let measuredOn: String?
    let registeredOn: String?
    let publishedAt: String?
    let laboratoryName: String?
    let filerName: String?
    let installationDocumentUrl: String?
    let hasAntennaTable: Bool?

    var id: String { url }

    var isMeasurement: Bool { kind == .measurement }

    var opensAntennas: Bool { isMeasurement && hasAntennaTable == true }

    var date: Date? {
        guard let raw = measuredOn ?? registeredOn ?? publishedAt else { return nil }
        return APIDate.parse(raw) ?? APIDate.day(raw)
    }

    var issuer: String? { laboratoryName ?? filerName }
}

extension Sequence where Element == EMFReport {
    var latestMeasurement: EMFReport? {
        filter(\.isMeasurement)
            .compactMap { report in report.date.map { (report: report, date: $0) } }
            .max { $0.date < $1.date }?.report
    }
}

struct EMFAntennaReport: Decodable, Sendable {
    struct Head: Decodable, Sendable {
        var url: String?
        let measuredOn: String?
        var laboratoryName: String?
    }

    struct TiltRange: Decodable, Hashable, Sendable {
        let min: Double
        let max: Double
    }

    struct Band: Decodable, Hashable, Sendable {
        let label: String?
        let rat: Rat?
        let frequencyMhz: Double
        let eirpWatts: Double?
        let tiltRange: TiltRange?
        let measuredTilt: Double?
    }

    struct Antenna: Decodable, Sendable {
        var rowNumber: Int?
        var model: String?
        var manufacturer: String?
        var heightMeters: Double = 0
        // Nil means the report gives no direction, not an omnidirectional antenna
        let azimuth: Double?
        var totalEirpWatts: Double?
        var bands: [Band] = []
    }

    let report: Head?
    let antennas: [Antenna]
}

extension EMFAntennaReport.Antenna {
    private enum CodingKeys: String, CodingKey {
        case rowNumber, model, manufacturer, heightMeters, azimuth, totalEirpWatts, bands
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rowNumber = try container.decodeIfPresent(Int.self, forKey: .rowNumber)
        model = try container.decodeIfPresent(String.self, forKey: .model)?.nonBlankValue
        manufacturer = try container.decodeIfPresent(String.self, forKey: .manufacturer)?.nonBlankValue
        heightMeters = try container.decodeIfPresent(Double.self, forKey: .heightMeters) ?? 0
        azimuth = try container.decodeIfPresent(Double.self, forKey: .azimuth)
        totalEirpWatts = try container.decodeIfPresent(Double.self, forKey: .totalEirpWatts)
        bands = try container.decodeIfPresent([EMFAntennaReport.Band].self, forKey: .bands) ?? []
    }
}
