import Foundation

struct StationSort: Hashable {
    enum Field: CaseIterable, Identifiable {
        case relevance, nearest, updated, added, siteID

        var id: Self { self }

        var title: String {
            switch self {
            case .relevance: String(localized: "Relevance", comment: "Sort option: best search matches first")
            case .nearest: String(localized: "Distance", comment: "Sort option: nearest stations first")
            case .updated: String(localized: "Date updated", comment: "Sort option")
            case .added: String(localized: "Date added", comment: "Sort option")
            case .siteID: String(localized: "Station ID", comment: "Sort option")
            }
        }

        var hasDirection: Bool { self == .updated || self == .added || self == .siteID }

        var startsDescending: Bool { self == .updated || self == .added }

        // `/stations` rejects `q` and `/search` can't sort by distance
        static func offered(hasText: Bool, hasLocation: Bool) -> [Field] {
            if hasText { return [.relevance, .updated, .added, .siteID] }
            return hasLocation ? [.nearest, .updated, .added, .siteID] : [.updated, .added, .siteID]
        }

        fileprivate var key: String {
            switch self {
            case .relevance: "relevance"
            case .nearest: "distance"
            case .updated: "updatedAt"
            case .added: "createdAt"
            case .siteID: "siteId"
            }
        }
    }

    var field: Field
    var isDescending: Bool

    static let relevance = StationSort(field: .relevance, isDescending: false)
    static let nearest = StationSort(field: .nearest, isDescending: false)
    static let recentlyUpdated = StationSort(field: .updated, isDescending: true)

    // Relevance is `/search`'s own order, which takes no sort parameter
    var apiValue: String? {
        field == .relevance ? nil : rawValue
    }

    func applicable(hasText: Bool, hasLocation: Bool) -> StationSort {
        Field.offered(hasText: hasText, hasLocation: hasLocation).contains(field) ? self : .recentlyUpdated
    }

    func picking(_ field: Field) -> StationSort {
        guard field == self.field else { return StationSort(field: field, isDescending: field.startsDescending) }
        return field.hasDirection ? StationSort(field: field, isDescending: !isDescending) : self
    }

    var title: String {
        switch (field, isDescending) {
        case (.relevance, _): String(localized: "Best matches")
        case (.nearest, _): String(localized: "Nearby")
        case (.updated, true): String(localized: "Recently updated")
        case (.updated, false): String(localized: "Least recently updated")
        case (.added, true): String(localized: "Recently added")
        case (.added, false): String(localized: "Added longest ago")
        case (.siteID, false): String(localized: "Station ID, A to Z")
        case (.siteID, true): String(localized: "Station ID, Z to A")
        }
    }

    func listTitle(nearbyCity: String?) -> String {
        guard field == .nearest, let nearbyCity else { return title }
        return String(localized: "Nearby in \(nearbyCity)")
    }
}

extension StationSort: RawRepresentable {
    init?(rawValue: String) {
        let isDescending = rawValue.hasPrefix("-")
        let key = isDescending ? String(rawValue.dropFirst()) : rawValue
        guard let field = Field.allCases.first(where: { $0.key == key }), field.hasDirection || !isDescending else { return nil }
        self.init(field: field, isDescending: isDescending)
    }

    var rawValue: String {
        field.hasDirection && isDescending ? "-" + field.key : field.key
    }
}
