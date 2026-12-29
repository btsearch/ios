import Foundation

enum SubmissionPhotoLimits {
    static let maxPhotos = 10
    static let maxMegabytes = 20
    static let minLongSide = 640
    static let minShortSide = 480
    static let noteMaxLength = 100
    private static let displayMaxSide = 2048

    // The server measures its 2048 px copy, so a thin panorama can be too small
    static func isLargeEnough(width: Int, height: Int) -> Bool {
        let long = max(width, height)
        let scale = min(1, Double(displayMaxSide) / Double(max(long, 1)))
        let displayLong = Int((Double(long) * scale).rounded())
        let displayShort = Int((Double(min(width, height)) * scale).rounded())
        return displayShort >= minShortSide && displayLong >= minLongSide
    }
}

struct SubmissionPhoto: Decodable, Identifiable, Hashable, Sendable {
    let id: String
    let urls: Photo.URLs
    var note: String?
    var takenAt: Date?
    var isMain: Bool

    var thumbURL: URL? { urls.thumb.url }
    var displayURL: URL? { urls.display.url }

    private enum CodingKeys: String, CodingKey {
        case id, urls, note, takenAt, isMain
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        urls = try container.decode(Photo.URLs.self, forKey: .urls)
        note = try container.decodeIfPresent(String.self, forKey: .note)
        takenAt = try container.decodeIfPresent(Date.self, forKey: .takenAt)
        isMain = try container.decodeIfPresent(Bool.self, forKey: .isMain) ?? false
    }
}

// The server replaces all the picks with the ones it gets
struct SubmissionPhotoPicks: Encodable, Equatable, Sendable {
    var selectIds: [String] = []
    var removeIds: [String] = []
    var mainPhotoId: String?

    var isEmpty: Bool { self == Self() }

    // The main photo must be among the selected ones, even if the station already shows it
    func allowed(for action: Submission.Action) -> SubmissionPhotoPicks? {
        guard action != .delete else { return nil }
        var selected = selectIds
        if let mainPhotoId, !selected.contains(mainPhotoId) { selected.append(mainPhotoId) }
        let removed = action == .update ? removeIds.filter { !selected.contains($0) } : []
        return SubmissionPhotoPicks(selectIds: selected, removeIds: removed, mainPhotoId: mainPhotoId)
    }

    func isSame(as other: SubmissionPhotoPicks) -> Bool {
        Set(selectIds) == Set(other.selectIds) && Set(removeIds) == Set(other.removeIds) && mainPhotoId == other.mainPhotoId
    }
}

struct SubmissionPhotosInput: Encodable, Sendable {
    let picks: SubmissionPhotoPicks
    let uploadCount: Int

    var isEmpty: Bool { picks.isEmpty && uploadCount == 0 }

    private enum CodingKeys: String, CodingKey {
        case uploadCount, selectIds, removeIds, mainPhotoId
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        if uploadCount > 0 { try container.encode(uploadCount, forKey: .uploadCount) }
        if !picks.selectIds.isEmpty { try container.encode(picks.selectIds, forKey: .selectIds) }
        if !picks.removeIds.isEmpty { try container.encode(picks.removeIds, forKey: .removeIds) }
        try container.encodeIfPresent(picks.mainPhotoId, forKey: .mainPhotoId)
    }
}

// `isMain` only takes `true`, to unset it make another photo the main one
struct SubmissionPhotoEdit: Encodable, Equatable, Sendable {
    var note: ProposedValue<String>?
    var takenAt: ProposedValue<Date>?
    var makesMain = false

    var isEmpty: Bool { self == Self() }

    private enum CodingKeys: String, CodingKey {
        case note, takenAt, isMain
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfChanged(note, forKey: .note)
        try container.encodeIfChanged(takenAt?.map(APIDate.string), forKey: .takenAt)
        if makesMain { try container.encode(true, forKey: .isMain) }
    }
}
