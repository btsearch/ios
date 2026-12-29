import Foundation

enum Azimuth: Hashable, Comparable, Sendable {
    case degrees(Int)
    case omni

    init(_ degrees: Int?) {
        guard let degrees, degrees != Sector.omnidirectional else {
            self = .omni
            return
        }
        self = .degrees(degrees)
    }

    init(_ degrees: Double) {
        guard degrees != Double(Sector.omnidirectional) else {
            self = .omni
            return
        }
        let rounded = Int(degrees.rounded()) % Sector.omnidirectional
        self = .degrees(rounded < 0 ? rounded + Sector.omnidirectional : rounded)
    }

    init?(entered degrees: Int) {
        if degrees == Sector.omnidirectional {
            self = .omni
        } else if Self.validDegrees.contains(degrees) {
            self = .degrees(degrees)
        } else {
            return nil
        }
    }

    static let validDegrees = 0..<Sector.omnidirectional

    static func turn(from: Int, to: Int) -> Int {
        let difference = abs(from - to) % Sector.omnidirectional
        return min(difference, Sector.omnidirectional - difference)
    }

    static func turn(from: Double, to: Double) -> Double {
        let circle = Double(Sector.omnidirectional)
        let difference = abs(from - to).truncatingRemainder(dividingBy: circle)
        return min(difference, circle - difference)
    }

    var degrees: Int? {
        if case let .degrees(value) = self { return value }
        return nil
    }

    var isValid: Bool {
        degrees.map { Self.validDegrees.contains($0) } ?? true
    }

    var title: String { label(omni: String(localized: "Omnidirectional")) }

    var shortTitle: String { label(omni: String(localized: "Omni")) }

    var degreesLabel: String { "\(degrees ?? Sector.omnidirectional)°" }

    private func label(omni: String) -> String {
        switch self {
        case let .degrees(value): "\(value)°"
        case .omni: omni
        }
    }
}

extension Azimuth {
    static func directions(of sectors: [Sector]?) -> Set<Azimuth> {
        Set((sectors ?? []).map { Azimuth($0.azimuth) }.filter(\.isValid))
    }
}
