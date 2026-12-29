import Foundation

enum StationTab: CaseIterable {
    case details, azimuths, comments, photos

    var title: String {
        switch self {
        case .details: String(localized: "Details")
        case .azimuths: String(localized: "Azimuths")
        case .comments: String(localized: "Comments")
        case .photos: String(localized: "Photos")
        }
    }
}
