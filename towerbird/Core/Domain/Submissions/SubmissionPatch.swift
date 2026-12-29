import Foundation

// The server replaces every part it gets, so a changed part is sent whole
struct SubmissionPatch: Encodable, Sendable {
    enum Part: Hashable, Sendable, CaseIterable {
        case station, location, sectors, cells
    }

    let edits: SubmissionChange.Edits
    let replaced: Set<Part>
    let note: ProposedValue<String>?
    var photos: SubmissionPhotoPicks?

    var isEmpty: Bool { replaced.isEmpty && note == nil && photos == nil }

    private enum CodingKeys: String, CodingKey {
        case station, location, sectors, cells, note, photos
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if replaced.contains(.station) { try container.encode(edits.station ?? SubmissionChange.StationFields(), forKey: .station) }
        if replaced.contains(.location) { try container.encode(edits.location ?? SubmissionChange.LocationFields(), forKey: .location) }
        if replaced.contains(.sectors) { try container.encode(edits.sectors ?? [], forKey: .sectors) }
        if replaced.contains(.cells) { try container.encode(edits.cells ?? [], forKey: .cells) }
        try container.encodeIfChanged(note, forKey: .note)
        try container.encodeIfPresent(photos, forKey: .photos)
    }

    static func replacedParts(_ current: SubmissionChange.Edits, comparedWith stored: SubmissionChange.Edits) -> Set<Part> {
        Set(Part.allCases.filter { part in
            switch part {
            case .station: current.station != stored.station
            case .location: current.location != stored.location
            case .sectors: (current.sectors ?? []) != (stored.sectors ?? [])
            case .cells: (current.cells ?? []) != (stored.cells ?? [])
            }
        })
    }
}
