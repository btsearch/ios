import UIKit

enum MarkerRing: String, CaseIterable, Sendable {
    case standard, awaitingCells, inactive

    init(statuses: [StationStatus?]) {
        guard let first = statuses.first, statuses.allSatisfy({ $0 == first }) else {
            self = .standard
            return
        }
        switch first {
        case .awaitingCells?: self = .awaitingCells
        case .inactive?: self = .inactive
        default: self = .standard
        }
    }

    var status: StationStatus? {
        switch self {
        case .standard: nil
        case .awaitingCells: .awaitingCells
        case .inactive: .inactive
        }
    }

    var color: UIColor {
        switch self {
        case .standard: .white
        case .awaitingCells: UIColor(hex: 0xEAB308)
        case .inactive: UIColor(hex: 0xEF4444)
        }
    }
}
