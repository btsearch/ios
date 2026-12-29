import CoreLocation
import Foundation
@testable import towerbird

typealias EditJSON = [String: Any]

enum EditFixtures {
    static let plusID = 4
    static let tMobileID = 5
    static let orangeID = 6
    static let playID = 7
    static let orangePlmn = "26003"
    static let tMobilePlmn = "26002"

    static let poland: EditJSON = [
        "code": "PL",
        "isVisible": true,
        "contributions": "open",
        "capabilities": ["official": true, "microwaveLinks": true, "emf": true],
    ]

    static func operatorJSON(_ id: Int, name: String, shortCode: String, priority: Int, plmn: String, links: [Int] = [], conventions: EditJSON? = nil) -> EditJSON {
        var json: EditJSON = [
            "id": id,
            "countryCode": "PL",
            "brandId": priority,
            "name": name,
            "shortCode": shortCode,
            "sortPriority": priority,
            "primaryPlmn": plmn,
            "plmns": [["plmn": plmn]],
            "links": links.map { ["kind": "jvMember", "operatorId": $0] },
        ]
        if let conventions { json["conventions"] = conventions }
        return json
    }

    static var plus: EditJSON { operatorJSON(plusID, name: "Plus", shortCode: "PLUS", priority: 1, plmn: "26001") }
    static var tMobile: EditJSON { operatorJSON(tMobileID, name: "T-Mobile", shortCode: "TMPL", priority: 2, plmn: tMobilePlmn) }
    static var orange: EditJSON { operatorJSON(orangeID, name: "Orange", shortCode: "OPL", priority: 3, plmn: orangePlmn) }
    static var play: EditJSON { operatorJSON(playID, name: "Play", shortCode: "PLAY", priority: 4, plmn: "26006") }
    static var operators: [EditJSON] { [plus, tMobile, orange, play] }

    static func operatorConventions(gnbidLength: Int = 24, identifierKinds: [String] = [], lteSectorRule: EditJSON? = nil, defaultEarfcns: [EditJSON] = []) -> EditJSON {
        var json: EditJSON = ["gnbidLength": gnbidLength, "identifierKinds": identifierKinds, "defaultEarfcns": defaultEarfcns]
        if let lteSectorRule { json["lteSectorRule"] = lteSectorRule }
        return json
    }

    static let allIdentifierKinds = ["networksId", "networksName", "operatorName"]

    static func band(_ id: Int, _ rat: String, code: String?, number: Int?, name: String, mhz: Int?, duplex: String?, variant: String? = nil) -> EditJSON {
        var json: EditJSON = ["id": id, "rat": rat, "name": name]
        if let code { json["code"] = code }
        if let number { json["number"] = number }
        if let mhz { json["labelMhz"] = mhz }
        if let duplex { json["duplex"] = duplex }
        if let variant { json["variant"] = variant }
        return json
    }

    static let bands: [EditJSON] = [
        band(1, "lte", code: "B20", number: 20, name: "LTE 800", mhz: 800, duplex: "fdd"),
        band(2, "lte", code: "B3", number: 3, name: "LTE 1800", mhz: 1800, duplex: "fdd"),
        band(3, "nr", code: "n78", number: 78, name: "NR 3500", mhz: 3500, duplex: "tdd"),
        band(4, "gsm", code: nil, number: nil, name: "GSM 900", mhz: 900, duplex: "fdd"),
    ]

    static let regions: [EditJSON] = [
        ["id": 7, "countryCode": "PL", "code": "14", "name": "Mazowieckie"],
        ["id": 12, "countryCode": "PL", "code": "24", "name": "Silesian"],
        ["id": 13, "countryCode": "PL", "code": "12", "name": "Lesser Poland"],
        ["id": 40, "countryCode": "CZ", "name": "Moravian-Silesian"],
    ]

    @MainActor
    static func catalog(countries: [EditJSON] = [poland], operators: [EditJSON] = operators, bands: [EditJSON] = bands, regions: [EditJSON] = regions) -> Catalog {
        let lookups = ["countries": countries, "operators": operators, "bands": bands, "regions": regions, "brands": []]
        do {
            return try makeCatalog(lookups.mapValues { String(decoding: data($0), as: UTF8.self) })
        } catch {
            fatalError("test catalog: \(error)")
        }
    }

    static let location: EditJSON = [
        "id": 501,
        "countryCode": "PL",
        "regionId": 12,
        "city": "Katowice",
        "address": "ul. Francuska 101",
        "latitude": 50.24,
        "longitude": 19.02,
    ]

    static func cell(_ id: Int, _ rat: Rat, _ values: EditJSON = [:]) -> EditJSON {
        var json = values
        json["id"] = id
        json["rat"] = rat.rawValue
        return json
    }

    static func station(
        id: Int = 1862,
        operator info: EditJSON? = orange,
        cells: [EditJSON] = [],
        sectors: [(Int, Int?)] = [],
        hostStationID: Int? = nil,
        location: EditJSON? = location,
        extra: EditJSON = [:]
    ) -> Station {
        var json: EditJSON = [
            "id": id,
            "siteId": String(id),
            "status": "active",
            "isConfirmed": true,
            "identifiers": [EditJSON](),
            "cells": cells,
            "sectors": sectors.map { sector -> EditJSON in
                var json: EditJSON = ["id": sector.0]
                if let azimuth = sector.1 { json["azimuth"] = azimuth }
                return json
            },
        ]
        if let info {
            json["operatorId"] = info["id"]
            json["operator"] = info
        }
        if let location {
            json["location"] = location
            json["locationId"] = location["id"]
        }
        if let hostStationID { json["hostStationId"] = hostStationID }
        json.merge(extra) { _, new in new }
        return decode(Station.self, json)
    }

    static func decode<T: Decodable>(_ type: T.Type, _ json: Any) -> T {
        do {
            return try JSONDecoder.api.decode(T.self, from: data(json))
        } catch {
            fatalError("\(T.self): \(error)")
        }
    }

    static func data(_ json: Any) -> Data {
        do {
            return try JSONSerialization.data(withJSONObject: json, options: [.sortedKeys, .fragmentsAllowed])
        } catch {
            fatalError("\(error)")
        }
    }

    static func encoded(_ value: some Encodable) -> String {
        do {
            return normalized(try JSONEncoder().encode(value))
        } catch {
            fatalError("\(error)")
        }
    }

    static func normalized(_ json: String) -> String {
        normalized(Data(json.utf8))
    }

    private static func normalized(_ data: Data) -> String {
        do {
            let object = try JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)
            return String(decoding: try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .fragmentsAllowed]), as: UTF8.self)
        } catch {
            fatalError("\(error)")
        }
    }

    @MainActor
    static func draft(_ station: Station, catalog: Catalog? = nil) -> StationDraft {
        StationDraft(station: station, catalog: catalog ?? EditFixtures.catalog())
    }
}
