import SwiftUI

extension Submission.Action {
    var title: String {
        switch self {
        case .create: String(localized: "New station")
        case .update: String(localized: "Update", comment: "Noun: a change to a station")
        case .delete: String(localized: "Removal", comment: "Noun: a request to remove a station")
        case .other: String(localized: "Change", comment: "Noun: a submission whose kind this version of the app doesn't know")
        }
    }
}

extension Submission.Status {
    var title: String {
        switch self {
        case .pending: String(localized: "Pending")
        case .accepted: String(localized: "Approved")
        case .rejected: String(localized: "Rejected")
        case .other: String(localized: "Unknown status")
        }
    }

    var tint: Color {
        switch self {
        case .pending: .orange
        case .accepted: .green
        case .rejected: .red
        case .other: .secondary
        }
    }
}

extension Catalog {
    func title(for submission: Submission) -> String {
        guard let parts = titleParts(for: submission) else { return Submission.Action.create.title }
        return "\(parts.operatorName) \(parts.siteID)"
    }

    func titleParts(for submission: Submission) -> (operatorName: String, siteID: String)? {
        if let station = submission.station { return (operatorName(for: station), station.displayID) }
        let name = operatorName(submission.operatorId)
        if let siteID = submission.proposedSiteID { return (name, siteID) }
        if let id = submission.stationId { return (name, "#\(id)") }
        return nil
    }
}

extension Submission {
    var placeLine: String? {
        let live = String.commaJoined(station?.location?.address, station?.location?.city)
        let proposed = String.commaJoined(changes.location?.address?.value, changes.location?.city?.value)
        return live.nonBlankValue ?? proposed.nonBlankValue
    }
}
