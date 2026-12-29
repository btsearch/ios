import Foundation

enum EstimatedStationTab: CaseIterable {
    case details, directions

    var title: String {
        switch self {
        case .details: String(localized: "Details")
        case .directions: String(localized: "Measured directions")
        }
    }
}
