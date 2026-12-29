import Foundation

struct TrailsLegend: Equatable {
    private static let levelRowGroups: [[Rat]] = [[.nr, .lte], [.umts], [.gsm]]

    let networks: [Operator]
    let shown: Operator
    var isMine = false
    var myTrailsSwitch: Bool?
    var rats: [Rat] = []
    var isPrivate = false
    var isZoomedOut = false
    var status = TrailsStatus.shown

    var note: TrailsNote? {
        if isZoomedOut { return .zoomedOut }
        if isPrivate { return .isPrivate }
        switch status {
        case .failed: return .failed
        case .noneHere: return .noneHere
        case .shown: return nil
        }
    }

    var levelRows: [[Rat]] {
        Self.levelRowGroups.map { row in row.filter { rats.isEmpty || rats.contains($0) } }.filter { !$0.isEmpty }
    }
}

enum TrailsNote: Equatable {
    case zoomedOut, isPrivate, failed, noneHere
}

enum TrailsGap: Equatable {
    case noNetworks, allPrivate
}

enum PrivateCountries {
    case some, all

    init?(_ countryCodes: [String], sharesObservations: (String?) -> Bool) {
        let privateCount = countryCodes.count { !sharesObservations($0) }
        guard privateCount > 0 else { return nil }
        self = privateCount == countryCodes.count ? .all : .some
    }
}
