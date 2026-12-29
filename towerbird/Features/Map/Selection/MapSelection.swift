enum MapSelection: Hashable, Sendable {
    case location(Int)
    case register(Int)
    case links([Int])
    case plannedEMF(String)
    case estimatedSite(Int)
    case userLocation

    private enum Prefix {
        static let location = "db-"
        static let register = "uke-"
        static let plannedEMF = "emf-"
        static let estimatedSite = "est-"
    }

    var featureID: String? {
        switch self {
        case let .location(id): Prefix.location + String(id)
        case let .register(id): Prefix.register + String(id)
        case let .plannedEMF(id): Prefix.plannedEMF + id
        case let .estimatedSite(id): Prefix.estimatedSite + String(id)
        case .links, .userLocation: nil
        }
    }

    init?(featureID: String) {
        if let id = Self.number(after: Prefix.location, in: featureID) {
            self = .location(id)
        } else if let id = Self.number(after: Prefix.register, in: featureID) {
            self = .register(id)
        } else if let id = Self.number(after: Prefix.estimatedSite, in: featureID) {
            self = .estimatedSite(id)
        } else if featureID.hasPrefix(Prefix.plannedEMF) {
            self = .plannedEMF(String(featureID.dropFirst(Prefix.plannedEMF.count)))
        } else {
            return nil
        }
    }

    var isPlace: Bool {
        switch self {
        case .links: false
        case .location, .register, .plannedEMF, .estimatedSite, .userLocation: true
        }
    }

    var source: MapFilters.Source? {
        switch self {
        case .location: .database
        case .register: .register
        case .links, .plannedEMF, .estimatedSite, .userLocation: nil
        }
    }

    private static func number(after prefix: String, in featureID: String) -> Int? {
        guard featureID.hasPrefix(prefix) else { return nil }
        return Int(featureID.dropFirst(prefix.count))
    }
}
