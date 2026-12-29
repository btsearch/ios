import Foundation
@testable import towerbird

enum StationTestFixtures {
    static let plus = 4
    static let tMobile = 5
    static let orange = 6
    static let play = 7

    @MainActor private static var catalogs: [String: Catalog] = [:]

    @MainActor
    static func catalog(playPlmns: [String] = ["26006"]) throws -> Catalog {
        let key = playPlmns.joined(separator: "-")
        if let cached = catalogs[key] { return cached }
        let catalog = try makeCatalog([
            "countries": try json(countries),
            "operators": try json(operators(playPlmns: playPlmns)),
            "bands": try json(bands),
            "regions": try json(regions),
            "brands": try json(brands),
        ])
        catalogs[key] = catalog
        return catalog
    }

    static func decode<T: Decodable>(_ object: Any, as type: T.Type = T.self) throws -> T {
        try decoded(T.self, json(object))
    }

    static var location: [String: Any] {
        ["id": 501, "countryCode": "PL", "regionId": 12, "city": "Katowice", "address": "ul. Francuska 101", "latitude": 50.24, "longitude": 19.02]
    }

    static func station(
        id: Int = 1862,
        operatorID: Int = orange,
        cells: [[String: Any]] = [],
        sectors: [[String: Any]] = [],
        hostStationID: Int? = nil,
        notes: String? = nil,
        identifiers: [[String: Any]] = []
    ) -> [String: Any] {
        var station: [String: Any] = [
            "id": id,
            "siteId": String(id),
            "operatorId": operatorID,
            "locationId": 501,
            "status": "active",
            "isConfirmed": true,
            "identifiers": identifiers,
            "location": location,
            "cells": cells,
            "sectors": sectors,
        ]
        if let hostStationID { station["hostStationId"] = hostStationID }
        if let notes { station["notes"] = notes }
        return station
    }

    static func cell(_ id: Int, _ rat: String, band: Int?, _ fields: [String: Any] = [:]) -> [String: Any] {
        var cell: [String: Any] = ["id": id, "rat": rat]
        if let band { cell["bandId"] = band }
        return cell.merging(fields) { _, new in new }
    }

    static func sector(_ id: Int, _ azimuth: Int?) -> [String: Any] {
        ["id": id, "azimuth": azimuth ?? NSNull()]
    }

    static func submission(
        id: String = "s1",
        action: String = "update",
        status: String = "pending",
        station: [String: Any]? = station(),
        changes: [String: Any] = [:],
        createdAt: String = "2026-11-09T10:00:00Z"
    ) -> [String: Any] {
        var submission: [String: Any] = [
            "id": id,
            "action": action,
            "status": status,
            "countryCode": "PL",
            "createdAt": createdAt,
            "changes": changes,
        ]
        if let station {
            submission["station"] = station
            submission["stationId"] = station["id"]
        }
        return submission
    }

    private static func json(_ object: Any) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object), as: UTF8.self)
    }

    private static var countries: [[String: Any]] {
        [["code": "PL", "isVisible": true, "contributions": "open", "capabilities": ["official": true, "microwaveLinks": true, "emf": true]]]
    }

    private static func operators(playPlmns: [String]) -> [[String: Any]] {
        func info(_ id: Int, brand: Int, name: String, short: String, plmns: [String]) -> [String: Any] {
            [
                "id": id, "countryCode": "PL", "brandId": brand, "name": name, "shortCode": short, "sortPriority": brand,
                "primaryPlmn": plmns[0], "links": [[String: Any]](), "plmns": plmns.map { ["plmn": $0] },
            ]
        }
        return [
            info(plus, brand: 1, name: "Plus", short: "PLUS", plmns: ["26001"]),
            info(tMobile, brand: 2, name: "T-Mobile", short: "TMPL", plmns: ["26002"]),
            info(orange, brand: 3, name: "Orange", short: "OPL", plmns: ["26003"]),
            info(play, brand: 4, name: "Play", short: "PLAY", plmns: playPlmns),
        ]
    }

    private static var bands: [[String: Any]] {
        [
            ["id": 1, "rat": "lte", "code": "B20", "number": 20, "name": "LTE 800", "labelMhz": 800, "duplex": "fdd"],
            ["id": 2, "rat": "lte", "code": "B3", "number": 3, "name": "LTE 1800", "labelMhz": 1800, "duplex": "fdd"],
            ["id": 3, "rat": "nr", "code": "n78", "number": 78, "name": "NR 3500", "labelMhz": 3500, "duplex": "tdd"],
            ["id": 4, "rat": "gsm", "name": "GSM 900", "labelMhz": 900, "duplex": "fdd"],
        ]
    }

    private static var regions: [[String: Any]] {
        [["id": 12, "countryCode": "PL", "name": "Śląskie"]]
    }

    private static var brands: [[String: Any]] {
        [
            ["id": 1, "slug": "plus", "name": "Plus", "color": "#24B570"],
            ["id": 2, "slug": "t-mobile", "name": "T-Mobile", "color": "#E2007A"],
            ["id": 3, "slug": "orange", "name": "Orange", "color": "#F59E0B"],
            ["id": 4, "slug": "play", "name": "Play", "color": "#8549CE"],
        ]
    }
}
