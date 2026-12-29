import Foundation

extension TowerbirdService {
    func myLists(containing target: StationTarget? = nil) async throws -> [UserList] {
        var query: [URLQueryItem] = [URLQueryItem(name: "owners", value: "mine"), URLQueryItem(name: "include", value: "operatorCounts"), URLQueryItem(name: "limit", value: String(PageLimit.lists))]
        query.add("stationIds", target?.stationID.map(String.init))
        query.add("officialSiteIds", target?.officialSiteID.map(String.init))
        return try await allPages("/lists", query: query, auth: .required)
    }

    func list(_ id: String) async throws -> UserList {
        try await api.data(Endpoint(.get, "/lists/\(id)", query: [URLQueryItem(name: "include", value: "items")]))
    }

    func listStations(listID: String) async throws -> [Station] {
        let query = [
            URLQueryItem(name: "listId", value: listID),
            URLQueryItem(name: "statuses", value: Self.allStatuses),
            URLQueryItem(name: "include", value: "operator,location,cells"),
            URLQueryItem(name: "limit", value: String(PageLimit.listStations))
        ]
        return try await allPages("/stations", query: query)
    }

    func listOfficialSites(listID: String) async throws -> [OfficialSite] {
        let query = [
            URLQueryItem(name: "listId", value: listID),
            URLQueryItem(name: "include", value: Self.officialSiteInclude),
            URLQueryItem(name: "limit", value: String(PageLimit.listRegisterSites))
        ]
        return try await allPages("/official/sites", query: query)
    }

    func listMicrowaveLinks(listID: String) async throws -> [MicrowaveLink] {
        let query = [URLQueryItem(name: "listId", value: listID), URLQueryItem(name: "limit", value: String(Self.maxMicrowaveLinks))]
        return try await api.page(Endpoint(.get, "/official/microwave-links", query: query), as: MicrowaveLink.self).data
    }

    func createList(name: String, isPublic: Bool, notifications: Bool, containing target: StationTarget?) async throws -> UserList {
        let body = NewListBody(name: name, isPublic: isPublic, notificationsEnabled: notifications, items: ListItems(target.map { [$0] } ?? []))
        return try await api.data(Endpoint.json(.post, "/lists", body: body))
    }

    func removeItems(_ targets: [StationTarget], fromList id: String) async throws {
        let body = ListItemsBody(addItems: nil, removeItems: ListItems(targets))
        try await api.send(Endpoint.json(.patch, "/lists/\(id)", body: body))
    }

    func setListed(_ isListed: Bool, for target: StationTarget, inList id: String) async throws {
        let items = ListItems([target])
        let body = ListItemsBody(addItems: isListed ? items : nil, removeItems: isListed ? nil : items)
        try await api.send(Endpoint.json(.patch, "/lists/\(id)", body: body))
    }

    func setListNotifications(_ id: String, enabled: Bool) async throws {
        try await api.send(Endpoint.json(.patch, "/lists/\(id)", body: ListNotificationsBody(notificationsEnabled: enabled)))
    }

    func deleteList(_ id: String) async throws {
        try await api.send(Endpoint(.delete, "/lists/\(id)"))
    }
}

private struct ListItems: Encodable, Sendable {
    let stationIds: [Int]?
    let officialSiteIds: [Int]?

    init(_ targets: [StationTarget]) {
        let stationIDs = targets.compactMap(\.stationID)
        let siteIDs = targets.compactMap(\.officialSiteID)
        stationIds = stationIDs.isEmpty ? nil : stationIDs
        officialSiteIds = siteIDs.isEmpty ? nil : siteIDs
    }
}

private struct NewListBody: Encodable, Sendable {
    let name: String
    let isPublic: Bool
    let notificationsEnabled: Bool
    let items: ListItems
}

private struct ListItemsBody: Encodable, Sendable {
    let addItems: ListItems?
    let removeItems: ListItems?
}

private struct ListNotificationsBody: Encodable, Sendable {
    let notificationsEnabled: Bool
}
