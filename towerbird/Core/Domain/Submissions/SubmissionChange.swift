import Foundation

struct SubmissionChange: Encodable, Sendable {
    struct Edits: Equatable, Sendable {
        var station: StationFields?
        var location: LocationFields?
        var sectors: [SectorChange]?
        var cells: [CellChange]?
    }

    struct StationFields: Encodable, Equatable, Sendable {
        struct Identifier: Encodable, Equatable, Sendable {
            let kind: StationIdentifierKind
            let value: String?

            private enum CodingKeys: String, CodingKey {
                case kind, value
            }

            func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(kind.rawValue, forKey: .kind)
                try container.encode(value, forKey: .value)
            }
        }

        struct Backhaul: Encodable, Equatable, Sendable {
            let medium: String
            let speedMbps: Int?
            let model: String?

            private enum CodingKeys: String, CodingKey {
                case medium, speedMbps, model
            }

            func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(medium, forKey: .medium)
                try container.encode(speedMbps, forKey: .speedMbps)
                try container.encode(model, forKey: .model)
            }
        }

        var operatorId: Int?
        var hostStationId: ProposedValue<Int>?
        var siteId: ProposedValue<String>?
        var notes: ProposedValue<String>?
        var identifiers: [Identifier]?
        var backhaul: ProposedValue<Backhaul>?

        var isEmpty: Bool { self == Self() }

        private enum CodingKeys: String, CodingKey {
            case operatorId, hostStationId, siteId, notes, identifiers, backhaul
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(operatorId, forKey: .operatorId)
            try container.encodeIfChanged(hostStationId, forKey: .hostStationId)
            try container.encodeIfChanged(siteId, forKey: .siteId)
            try container.encodeIfChanged(notes, forKey: .notes)
            try container.encodeIfPresent(identifiers, forKey: .identifiers)
            try container.encodeIfChanged(backhaul, forKey: .backhaul)
        }
    }

    struct LocationFields: Encodable, Equatable, Sendable {
        struct Structure: Encodable, Equatable, Sendable {
            let type: String?
            let ownerId: Int?
            var ownerName: String? = nil
            let note: String?

            private enum CodingKeys: String, CodingKey {
                case type, ownerId, ownerName, note
            }

            // The server refuses ownerId next to ownerName, even as null
            func encode(to encoder: Encoder) throws {
                var container = encoder.container(keyedBy: CodingKeys.self)
                try container.encode(type, forKey: .type)
                if let ownerName {
                    try container.encode(ownerName, forKey: .ownerName)
                } else {
                    try container.encode(ownerId, forKey: .ownerId)
                }
                try container.encode(note, forKey: .note)
            }
        }

        var latitude: Double?
        var longitude: Double?
        var move: LocationMove?
        var regionId: Int?
        var city: ProposedValue<String>?
        var address: ProposedValue<String>?
        var structure: Structure?

        var isEmpty: Bool { self == Self() }

        private enum CodingKeys: String, CodingKey {
            case latitude, longitude, move, regionId, city, address, structure
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(latitude, forKey: .latitude)
            try container.encodeIfPresent(longitude, forKey: .longitude)
            try container.encodeIfPresent(move?.rawValue, forKey: .move)
            try container.encodeIfPresent(regionId, forKey: .regionId)
            try container.encodeIfChanged(city, forKey: .city)
            try container.encodeIfChanged(address, forKey: .address)
            try container.encodeIfPresent(structure, forKey: .structure)
        }
    }

    enum SectorChange: Encodable, Equatable, Sendable {
        // Cells in the same submission refer to the sector by `key`
        case create(key: String, azimuth: Int?)
        case update(id: Int, azimuth: Int?)
        case delete(id: Int)

        private enum CodingKeys: String, CodingKey {
            case action, id, key, azimuth
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case let .create(key, azimuth):
                try container.encode(Submission.Action.create.rawValue, forKey: .action)
                try container.encode(key, forKey: .key)
                try container.encode(azimuth, forKey: .azimuth)
            case let .update(id, azimuth):
                try container.encode(Submission.Action.update.rawValue, forKey: .action)
                try container.encode(id, forKey: .id)
                try container.encode(azimuth, forKey: .azimuth)
            case let .delete(id):
                try container.encode(Submission.Action.delete.rawValue, forKey: .action)
                try container.encode(id, forKey: .id)
            }
        }
    }

    struct CellChange: Encodable, Equatable, Sendable {
        let action: Submission.Action
        var id: Int?
        var rat: Rat?
        var bandId: Int?
        var mode: NRMode?
        var cellType: CellType?
        var values: [CellField: ProposedValue<Int>] = [:]
        var sector: ProposedValue<SectorRef>?
        var flags: [CellFlag: Bool] = [:]
        var plmns: [String]?
        var notes: ProposedValue<String>?

        var hasFields: Bool {
            bandId != nil || mode != nil || cellType != nil || !values.isEmpty || sector != nil || !flags.isEmpty || notes != nil || plmns != nil
        }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: FieldCodingKey.self)
            try container.encode(action.rawValue, forKey: FieldCodingKey("action"))
            try container.encodeIfPresent(id, forKey: FieldCodingKey("id"))
            try container.encodeIfPresent(rat?.rawValue, forKey: FieldCodingKey("rat"))
            try container.encodeIfPresent(bandId, forKey: FieldCodingKey("bandId"))
            try container.encodeIfPresent(mode?.rawValue, forKey: FieldCodingKey("mode"))
            try container.encodeIfPresent(cellType?.rawValue, forKey: FieldCodingKey("cellType"))
            for (field, value) in values {
                try container.encodeIfChanged(value, forKey: FieldCodingKey(field.rawValue))
            }
            switch sector {
            case nil:
                break
            case .cleared?:
                try container.encodeNil(forKey: FieldCodingKey("sectorId"))
            case let .set(.existing(id))?:
                try container.encode(id, forKey: FieldCodingKey("sectorId"))
            case let .set(.new(key))?:
                try container.encode(key, forKey: FieldCodingKey("sectorKey"))
            }
            for (flag, value) in flags {
                try container.encode(value, forKey: FieldCodingKey(flag.rawValue))
            }
            try container.encodeIfPresent(plmns, forKey: FieldCodingKey("plmns"))
            try container.encodeIfChanged(notes, forKey: FieldCodingKey("notes"))
        }
    }

    private static let origin = "manual"

    let action: Submission.Action
    let stationId: Int?
    var edits = Edits()
    var note: String?
    var photos: SubmissionPhotosInput?

    private enum CodingKeys: String, CodingKey {
        case action, stationId, origin, station, location, sectors, cells, note, photos
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(action.rawValue, forKey: .action)
        try container.encodeIfPresent(stationId, forKey: .stationId)
        try container.encode(Self.origin, forKey: .origin)
        try container.encodeIfPresent(edits.station, forKey: .station)
        try container.encodeIfPresent(edits.location, forKey: .location)
        try container.encodeIfPresent(edits.sectors, forKey: .sectors)
        try container.encodeIfPresent(edits.cells, forKey: .cells)
        try container.encodeIfPresent(note, forKey: .note)
        if let photos, !photos.isEmpty { try container.encode(photos, forKey: .photos) }
    }
}

enum LocationMove: String, Sendable, Codable {
    case station, location
}
