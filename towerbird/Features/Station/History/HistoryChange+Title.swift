import Foundation

extension HistoryChange {
    var title: String {
        func pick(_ create: String, _ update: String, _ delete: String) -> String {
            switch action {
            case .create: create
            case .delete: delete
            case .update, .other: update
            }
        }
        switch kind {
        case .station:
            return pick(String(localized: "Station created"), String(localized: "Station updated"), String(localized: "Station deactivated"))
        case .location:
            return pick(String(localized: "Location added"), String(localized: "Location updated"), String(localized: "Location removed"))
        case .cells:
            return pick(String(localized: "Cells added"), String(localized: "Cells updated"), String(localized: "Cells removed"))
        case .sectors: return String(localized: "Azimuths updated")
        case .identifiers:
            return pick(
                String(localized: "Network identifiers added"),
                String(localized: "Network identifiers updated"),
                String(localized: "Network identifiers removed")
            )
        case .backhaul:
            return pick(String(localized: "Backhaul added"), String(localized: "Backhaul updated"), String(localized: "Backhaul removed"))
        case .photos:
            return pick(String(localized: "Photos added"), String(localized: "Photo selection updated"), String(localized: "Photos removed"))
        case .other: return String(localized: "Change", comment: "Title of a history entry whose kind this version of the app doesn't know")
        }
    }
}
