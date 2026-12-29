import SwiftUI

extension OfficialSite {
    var statusTitle: String? {
        guard let status, status != .other else { return nil }
        return isInService
            ? String(localized: "site-in-service", defaultValue: "In service", comment: "A register station whose antennas are working")
            : String(localized: "site-not-in-service", defaultValue: "Not in service yet", comment: "A register station that is approved but not working yet")
    }

    static var expiredTitle: String {
        String(localized: "site-expired", defaultValue: "Expired", comment: "A register station whose permits have all expired")
    }

    var statusTint: Color {
        (isInService ? StationStatus.active : .awaitingCells).tint
    }

    var statusExplanation: String? {
        switch status {
        case .inService?:
            String(localized: "According to the register, the station's antennas are in service", comment: "Tooltip on a register station's In service status")
        case .approved?:
            String(
                localized: "According to the register, the station is approved but its antennas aren't in service yet",
                comment: "Tooltip on a register station's Not in service yet status"
            )
        case .other?, nil:
            nil
        }
    }
}
