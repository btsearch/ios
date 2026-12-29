import Foundation

struct TerrainProfile: Decodable, Identifiable, Sendable {
    struct Failure: Decodable, Sendable {
        let reason: String
        let message: String?
    }

    struct Report: Decodable, Sendable {
        let measuredOn: String?
    }

    enum Status: String, Sendable, OpenEnum {
        case pending, ready, failed, cancelled, other
    }

    let id: String
    let status: Status
    let antenna: TerrainAntenna?
    let report: Report?
    let result: TerrainResult?
    let failure: Failure?
    let candidates: [TerrainAntenna]?

    var isFinished: Bool {
        guard status != .pending else { return false }
        return result?.surfaceVerdict != .pending
    }

    var hasNoOutcome: Bool {
        failure == nil && (result == nil || !isFinished)
    }
}

struct TerrainAntenna: Decodable, Identifiable, Hashable, Sendable {
    let key: String
    let heightMeters: Double?
    let azimuth: Double?
    let frequencyMhz: Double?
    let technology: Rat?
    let labelMhz: Int?

    var id: String { key }

    var title: String {
        let tech = technology.map { $0.generation ?? $0.rawValue.uppercased() }
        let band = labelMhz.map { "\($0)" } ?? frequencyMhz.map { "\(Int($0))" }
        let direction = azimuth.map { Azimuth($0).shortTitle }
        return .commaJoined([tech, band].compactMap { $0 }.joined(separator: " "), direction)
    }
}

struct TerrainResult: Decodable, Sendable {
    enum Verdict: String, Sendable, OpenEnum {
        case clear, blocked, unknown, pending, other
    }

    enum Warning: String, Hashable, Sendable, OpenEnum {
        case emfReportUnavailable, emfReportUnreadable, antennaFromPermit, antennaFromSharedNetwork, outsideMainBeam
        case surfaceDataUnavailable, surfaceDataIncomplete, terrainDataIncomplete, elevationDataStale, other
    }

    let terrainVerdict: Verdict
    let surfaceVerdict: Verdict
    let distanceMeters: Double
    let bearing: Double
    let pathLossDb: Double
    let referenceFieldStrengthDbuvm: Double
    let obstacleDistanceMeters: Double?
    let samples: [TerrainSample]
    let warnings: [Warning]?

    var bearingDegrees: Int {
        (Int(bearing.rounded()) % 360 + 360) % 360
    }
}

struct TerrainSample: Decodable, Identifiable, Hashable, Sendable {
    let distanceMeters: Double
    let groundMeters: Double
    let surfaceMeters: Double?
    let sightLineMeters: Double

    var id: Double { distanceMeters }
}
