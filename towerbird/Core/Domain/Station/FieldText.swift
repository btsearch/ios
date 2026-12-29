import Foundation

extension CellField {
    var label: String {
        switch self {
        case .lac: "LAC"
        case .cid: "CID"
        case .bsic: "BSIC"
        case .rnc: "RNC"
        case .psc: "PSC"
        case .uarfcn: "UARFCN"
        case .tac: "TAC"
        case .enbid: "eNBID"
        case .clid: "CLID"
        case .pci: "PCI"
        case .earfcn: "EARFCN"
        case .gnbid: "gNBID"
        case .gnbidLength: String(localized: "gNBID length")
        case .arfcn: "ARFCN"
        }
    }
}

extension CellFlag {
    var label: String {
        switch self {
        case .supportsIot: "IoT"
        case .supportsRedCap: "RedCap"
        }
    }
}

extension StationIdentifierKind {
    func label(prefix: String? = nil, operator name: String? = nil) -> String {
        switch self {
        case .networksId:
            prefix.map { String(localized: "\($0) ID", comment: "A station's id in a shared network, after the mark shown before such ids, e.g. N! ID") }
                ?? String(localized: "N! ID")
        case .networksName: prefix.map(Self.named) ?? String(localized: "NetWorks name")
        case .operatorName: name.map(Self.named) ?? String(localized: "Operator name")
        }
    }

    private static func named(_ owner: String) -> String {
        String(localized: "\(owner) name", comment: "A station's name in its operator's own records, e.g. Orange name")
    }
}

@MainActor
enum FieldText {
    nonisolated static func label(for field: String) -> String {
        if let cellField = CellField(rawValue: field) { return cellField.label }
        if let flag = CellFlag(rawValue: field) { return flag.label }
        if let kind = StationIdentifierKind(rawValue: field) { return kind.label() }
        switch field {
        case "siteId": return String(localized: "Station ID")
        case "status": return String(localized: "Status")
        case "notes": return String(localized: "Notes")
        case "operatorId": return String(localized: "Operator")
        case "hostStationId": return String(localized: "Host station")
        case "isConfirmed": return String(localized: "Confirmed")
        case "location": return String(localized: "Location")
        case "regionId": return String(localized: "Region")
        case "city": return String(localized: "City")
        case "address": return String(localized: "Address")
        case "longitude": return String(localized: "Longitude")
        case "latitude": return String(localized: "Latitude")
        case "structureType": return String(localized: "Structure")
        case "structureOwner": return String(localized: "Structure owner")
        case "structureNote": return String(localized: "Structure note")
        case "mnoName": return String(localized: "MNO name")
        case "medium": return String(localized: "Backhaul type")
        case "speedMbps": return String(localized: "Speed (Mbps)")
        case "model": return String(localized: "Microwave link model")
        case "cellType": return String(localized: "Cell type")
        case "bandId": return String(localized: "Band")
        case "sector": return String(localized: "Azimuth")
        case "azimuths": return String(localized: "Azimuths")
        case "extraPlmns": return String(localized: "Networks")
        case "rat": return String(localized: "Technology")
        case "mode": return String(localized: "Mode")
        case "nodeName": return String(localized: "Node name")
        case "longCid": return String(localized: "Long CID")
        case "isEGsm": return "E-GSM"
        case "eci": return "ECI"
        case "nci": return "NCI"
        default:
            var words = ""
            for character in field {
                if character.isUppercase, !words.isEmpty { words += " " }
                words += words.isEmpty ? character.uppercased() : character.lowercased()
            }
            return words
        }
    }

    static func value(_ field: String, _ value: JSONValue?, catalog: Catalog) -> String? {
        guard let value else { return nil }
        if case .null = value { return field == "bandId" ? band(nil, catalog: catalog) : nil }
        if case let .string(text) = value, text.isEmpty { return .missingValue }

        func byID(_ text: (Int) -> String) -> String {
            value.integer.map(text) ?? value.display
        }

        func byRawValue(_ text: (String) -> String?) -> String? {
            guard case let .string(raw) = value else { return value.display }
            return text(raw)
        }

        switch field {
        case "bandId":
            return byID { band($0, catalog: catalog) }
        case "operatorId":
            return byID { operatorName($0, catalog: catalog) }
        case "regionId":
            return byID { regionName($0, catalog: catalog) }
        case "hostStationId":
            return byID { numbered($0) }
        case "extraPlmns":
            guard case let .array(codes) = value else { return value.display }
            return networks(codes.map(\.display), catalog: catalog) ?? .missingValue
        case "structureOwner":
            return byID { catalog.structureOwner($0)?.name ?? numbered($0) }
        case "structureType":
            return byRawValue { structureType($0) }
        case "status":
            return byRawValue { StationStatus(rawValue: $0)?.title ?? $0 }
        case "cellType":
            return byRawValue { CellType(rawValue: $0)?.title ?? $0 }
        case "medium":
            return byRawValue { BackhaulMedium.title(for: $0) }
        case "rat", "mode":
            return value.display.uppercased()
        case "location":
            guard case .object = value else { return value.display }
            let parts = [value["city"], value["address"]].compactMap { part -> String? in
                guard let part, case let .string(text) = part, !text.isEmpty else { return nil }
                return text
            }
            return parts.isEmpty ? value["id"]?.integer.map(numbered) : parts.joined(separator: ", ")
        case "sector":
            guard let azimuth = value["azimuth"] else { return value.display }
            return Self.azimuth(azimuth)
        case "azimuths":
            guard case let .array(values) = value else { return value.display }
            guard !values.isEmpty else { return .missingValue }
            return values.map(Self.azimuth).joined(separator: ", ")
        default:
            return value.display
        }
    }

    static func operatorName(_ id: Int, catalog: Catalog) -> String {
        catalog.operatorInfo(id)?.name ?? numbered(id)
    }

    static func regionName(_ id: Int, catalog: Catalog) -> String {
        catalog.region(id)?.name ?? numbered(id)
    }

    static func band(_ id: Int?, catalog: Catalog) -> String {
        guard let id else { return String(localized: "Unknown band") }
        return catalog.band(id)?.fullLabel ?? numbered(id)
    }

    static func networks(_ plmns: [String], catalog: Catalog) -> String? {
        plmns.isEmpty ? nil : plmns.map { catalog.plmnName($0) }.joined(separator: ", ")
    }

    nonisolated static func structureType(_ raw: String) -> String {
        let type = StructureType(rawValue: raw)
        return StructureType.all.contains(type) ? type.title : raw
    }

    nonisolated static func numbered(_ id: Int) -> String {
        "#\(id)"
    }

    private nonisolated static func azimuth(_ value: JSONValue) -> String {
        switch value {
        case .null: Azimuth.omni.title
        case let .number(degrees): Azimuth(Int(degrees)).title
        default: value.display + "°"
        }
    }
}
