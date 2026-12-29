import CoreLocation
import Foundation
import os

struct Submission: Decodable, Identifiable, Sendable {
    enum Action: String, Sendable, Codable, OpenEnum {
        case create, update, delete, other
    }

    enum Status: String, Sendable, OpenEnum {
        case pending, accepted, rejected, other
    }

    let id: String
    let action: Action
    let status: Status
    let stationId: Int?
    let countryCode: String?
    let note: String?
    let reviewNote: String?
    let reviewer: UserRef?
    let createdAt: Date
    let updatedAt: Date?
    let reviewedAt: Date?
    let station: Station?
    let changes: Changes

    var isPending: Bool { status == .pending }
    var operatorId: Int? { station?.operatorId ?? changes.station?.operatorId }
    var proposedSiteID: String? { changes.station?.siteId?.value }
    var comparesWithStation: Bool { action == .update && status != .accepted }

    private enum CodingKeys: String, CodingKey {
        case id, action, status, stationId, countryCode, note, reviewNote, reviewer, createdAt, updatedAt, reviewedAt, station, changes
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        action = try container.decodeIfPresent(Action.self, forKey: .action) ?? .other
        status = try container.decodeIfPresent(Status.self, forKey: .status) ?? .other
        stationId = try container.decodeIfPresent(Int.self, forKey: .stationId)
        countryCode = try container.decodeIfPresent(String.self, forKey: .countryCode)
        note = try container.decodeIfPresent(String.self, forKey: .note)?.nonBlankOriginal
        reviewNote = try container.decodeIfPresent(String.self, forKey: .reviewNote)?.nonBlankOriginal
        reviewer = try container.decodeIfPresent(UserRef.self, forKey: .reviewer)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? .distantPast
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        reviewedAt = try container.decodeIfPresent(Date.self, forKey: .reviewedAt)
        do {
            station = try container.decodeIfPresent(Station.self, forKey: .station)
        } catch {
            Logger.api.error("Submission station not read: \(String(describing: error))")
            station = nil
        }
        changes = try container.decodeIfPresent(Changes.self, forKey: .changes) ?? Changes()
    }
}

extension Submission: RevisionedRecord {}

extension Submission {
    struct Changes: Decodable, Sendable {
        var station: StationPart?
        var location: LocationPart?
        var sectors: [SectorEntry] = []
        var cells: [CellEntry] = []
        var photos: Photos?

        // Sectors without an action are a full list that replaces the station's azimuths
        var isCompleteSectorList: Bool { sectors.contains { $0.action == nil } }

        init() {}

        private enum CodingKeys: String, CodingKey {
            case station, location, sectors, cells, photos
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            station = try container.decodeIfPresent(StationPart.self, forKey: .station)
            location = try container.decodeIfPresent(LocationPart.self, forKey: .location)
            sectors = (try container.decodeIfPresent([SectorEntry].self, forKey: .sectors) ?? []).filter { $0.action != .other }
            cells = (try container.decodeIfPresent([CellEntry].self, forKey: .cells) ?? []).filter { $0.action != .other }
            photos = try container.decodeIfPresent(Photos.self, forKey: .photos)
        }
    }

    struct StationPart: Decodable, Sendable {
        struct Identifier: Decodable, Sendable {
            let kind: String
            let value: String?
        }

        struct Backhaul: Decodable, Sendable {
            let medium: ProposedValue<String>?
            let speedMbps: ProposedValue<Int>?
            let model: ProposedValue<String>?

            private enum CodingKeys: String, CodingKey {
                case medium, speedMbps, model
            }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                medium = try container.decodeProposed(String.self, forKey: .medium)
                speedMbps = try container.decodeProposed(Int.self, forKey: .speedMbps)
                model = try container.decodeProposed(String.self, forKey: .model)
            }
        }

        let siteId: ProposedValue<String>?
        let operatorId: Int?
        let notes: ProposedValue<String>?
        let identifiers: [Identifier]?
        let backhaul: ProposedValue<Backhaul>?
        let hostStationId: ProposedValue<Int>?

        private enum CodingKeys: String, CodingKey {
            case siteId, operatorId, notes, identifiers, backhaul, hostStationId
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            siteId = try container.decodeProposed(String.self, forKey: .siteId)
            operatorId = try container.decodeIfPresent(Int.self, forKey: .operatorId)
            notes = try container.decodeProposed(String.self, forKey: .notes)
            identifiers = try container.decodeIfPresent([Identifier].self, forKey: .identifiers)
            backhaul = try container.decodeProposed(Backhaul.self, forKey: .backhaul)
            hostStationId = try container.decodeProposed(Int.self, forKey: .hostStationId)
        }
    }

    struct LocationPart: Decodable, Sendable {
        struct Structure: Decodable, Sendable {
            let type: ProposedValue<String>?
            let ownerId: ProposedValue<Int>?
            let ownerName: String?
            let note: ProposedValue<String>?

            private enum CodingKeys: String, CodingKey {
                case type, ownerId, ownerName, note
            }

            init(from decoder: Decoder) throws {
                let container = try decoder.container(keyedBy: CodingKeys.self)
                type = try container.decodeProposed(String.self, forKey: .type)
                ownerId = try container.decodeProposed(Int.self, forKey: .ownerId)
                ownerName = try container.decodeIfPresent(String.self, forKey: .ownerName)
                note = try container.decodeProposed(String.self, forKey: .note)
            }
        }

        let latitude: Double?
        let longitude: Double?
        let move: LocationMove?
        let regionId: Int?
        let city: ProposedValue<String>?
        let address: ProposedValue<String>?
        let structure: Structure?

        var point: CLLocationCoordinate2D? { .at(latitude: latitude, longitude: longitude) }

        private enum CodingKeys: String, CodingKey {
            case latitude, longitude, move, regionId, city, address, structure
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            latitude = try container.decodeIfPresent(Double.self, forKey: .latitude)
            longitude = try container.decodeIfPresent(Double.self, forKey: .longitude)
            move = try container.decodeIfPresent(String.self, forKey: .move).flatMap(LocationMove.init(rawValue:))
            regionId = try container.decodeIfPresent(Int.self, forKey: .regionId)
            city = try container.decodeProposed(String.self, forKey: .city)
            address = try container.decodeProposed(String.self, forKey: .address)
            structure = try container.decodeIfPresent(Structure.self, forKey: .structure)
        }
    }

    struct SectorEntry: Decodable, Sendable {
        let action: Action?
        let id: Int?
        let key: String
        let azimuth: Int?

        private enum CodingKeys: String, CodingKey {
            case action, id, key, azimuth
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            action = try container.decodeIfPresent(Action.self, forKey: .action)
            let id = try container.decodeIfPresent(Int.self, forKey: .id)
            self.id = id
            key = try container.decodeIfPresent(String.self, forKey: .key) ?? id.map(Sector.storedKey) ?? ""
            azimuth = try container.decodeIfPresent(Int.self, forKey: .azimuth)
        }
    }

    // An update has all the values the cell will have, not only the changed ones
    struct CellEntry: Decodable, Sendable {
        let changeId: Int
        let action: Action
        let id: Int?
        let rat: Rat?
        let bandId: Int?
        let sectorId: Int?
        let sectorKey: String?
        let isSectorCleared: Bool
        let cellType: CellType?
        let notes: String?
        let mode: NRMode?
        let flags: [CellFlag: Bool]
        let extraPlmns: [String]?
        let values: [CellField: ProposedValue<Int>]

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: FieldCodingKey.self)
            changeId = try container.decodeIfPresent(Int.self, forKey: FieldCodingKey("changeId")) ?? 0
            action = try container.decodeIfPresent(Action.self, forKey: FieldCodingKey("action")) ?? .other
            id = try container.decodeIfPresent(Int.self, forKey: FieldCodingKey("id"))
            rat = try container.decodeIfPresent(Rat.self, forKey: FieldCodingKey("rat"))
            bandId = try container.decodeIfPresent(Int.self, forKey: FieldCodingKey("bandId"))
            sectorId = try container.decodeIfPresent(Int.self, forKey: FieldCodingKey("sectorId"))
            sectorKey = try container.decodeIfPresent(String.self, forKey: FieldCodingKey("sectorKey"))
            isSectorCleared = try container.decodeIfPresent(Bool.self, forKey: FieldCodingKey("isSectorCleared")) ?? false
            cellType = try container.decodeIfPresent(CellType.self, forKey: FieldCodingKey("cellType"))
            notes = try container.decodeIfPresent(String.self, forKey: FieldCodingKey("notes"))
            mode = try container.decodeIfPresent(NRMode.self, forKey: FieldCodingKey("mode"))
            extraPlmns = try container.decodeIfPresent([String].self, forKey: FieldCodingKey("extraPlmns"))
            var flags: [CellFlag: Bool] = [:]
            for flag in CellFlag.allCases {
                flags[flag] = try container.decodeIfPresent(Bool.self, forKey: FieldCodingKey(flag.rawValue))
            }
            self.flags = flags
            var values: [CellField: ProposedValue<Int>] = [:]
            for field in CellField.allCases {
                values[field] = try container.decodeProposed(Int.self, forKey: FieldCodingKey(field.rawValue))
            }
            self.values = values
        }
    }

    struct Photos: Decodable, Sendable {
        struct Pick: Decodable, Identifiable, Sendable {
            let id: String
            let urls: Photo.URLs?
            let isMain: Bool?

            var thumbURL: URL? { urls?.thumb.url }
            var displayURL: URL? { urls?.display.url }
        }

        let announcedCount: Int
        let uploadedCount: Int
        let selected: [Pick]
        let removed: [Pick]

        var picks: SubmissionPhotoPicks {
            SubmissionPhotoPicks(selectIds: selected.map(\.id), removeIds: removed.map(\.id), mainPhotoId: selected.first { $0.isMain == true }?.id)
        }

        private enum CodingKeys: String, CodingKey {
            case announcedCount, uploadedCount, selected, removed
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            announcedCount = try container.decodeIfPresent(Int.self, forKey: .announcedCount) ?? 0
            uploadedCount = try container.decodeIfPresent(Int.self, forKey: .uploadedCount) ?? 0
            selected = try container.decodeIfPresent([Pick].self, forKey: .selected) ?? []
            removed = try container.decodeIfPresent([Pick].self, forKey: .removed) ?? []
        }
    }
}
