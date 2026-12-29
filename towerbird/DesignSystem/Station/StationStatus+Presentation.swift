import SwiftUI

extension StationStatus {
    var title: String {
        switch self {
        case .active: String(localized: "Active")
        case .awaitingCells: String(localized: "station-status-awaiting", defaultValue: "Pending", comment: "Status of a station")
        case .inactive: String(localized: "Inactive")
        case .other: String(localized: "station-status-unknown", defaultValue: "Unknown", comment: "Status of a station")
        }
    }

    var symbol: String {
        switch self {
        case .active: "checkmark.circle.fill"
        case .awaitingCells: "clock.fill"
        case .inactive: "xmark.circle.fill"
        case .other: "questionmark.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .active: .green
        case .awaitingCells: .orange
        case .inactive: .red
        case .other: .secondary
        }
    }
}

extension Station {
    var statusExplanation: String? {
        let explanation: String
        switch status {
        case .active:
            explanation = String(localized: "The station is up and running", comment: "Tooltip on a station's Active status")
        case .awaitingCells:
            explanation = String(
                localized: "The station is being built, waiting to be switched on or has no cells in the database yet",
                comment: "Tooltip on a station's Pending status"
            )
        case .inactive:
            explanation = String(
                localized: "The station is switched off until further notice, taken down or replaced by another one",
                comment: "Tooltip on a station's Inactive status"
            )
        case .other:
            return nil
        }
        guard status != .active, let statusChangedAt else { return explanation }
        let changed = String(localized: "Status changed: \(Formatting.fullDateTime(statusChangedAt))", comment: "Second line of a station's status tooltip, with the date and time the status last changed")
        return "\(explanation)\n\(changed)"
    }
}
