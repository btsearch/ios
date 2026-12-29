@testable import towerbird

extension EstimatedSite {
    static func fixture(
        id: Int,
        node: Node = .enb(100),
        operatorID: Int? = 1,
        guests: [Int] = [],
        latitude: Double = 52,
        longitude: Double = 21,
        placement: Placement? = nil,
        people: Int? = nil,
        status: Status = .unmatched,
        matched: Int? = nil,
        suggested: Int? = nil,
        isPublic: Bool = true,
        isMine: Bool = false,
        firstSeenOn: String? = nil,
        lastSeenOn: String? = nil,
        evidence: Evidence? = nil,
        notPublicReasons: Set<NotPublicReason> = []
    ) -> EstimatedSite {
        EstimatedSite(
            id: id, node: node, operatorId: operatorID, guestOperatorIds: guests, countryCode: "PL", latitude: latitude, longitude: longitude,
            placement: placement, people: people, status: status, matchedStationId: matched, suggestedStationId: suggested,
            isPublic: isPublic, isMine: isMine, firstSeenOn: firstSeenOn, lastSeenOn: lastSeenOn, cells: [],
            evidence: evidence, notPublicReasons: notPublicReasons
        )
    }
}
