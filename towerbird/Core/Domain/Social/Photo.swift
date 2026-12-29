import Foundation

struct Photo: Decodable, Identifiable, Hashable, Sendable {
    struct URLs: Decodable, Hashable, Sendable {
        let thumb: UploadLink
        let display: UploadLink
        let full: UploadLink?
    }

    struct Selection: Decodable, Hashable, Sendable {
        let stationId: Int
        let isMain: Bool?
        let station: StationRef?
    }

    let id: String
    let locationId: Int?
    let urls: URLs
    let width: Int?
    let height: Int?
    let note: String?
    let takenAt: Date?
    let createdAt: Date?
    let author: UserRef?
    let location: Location?
    let selections: [Selection]?

    var thumbURL: URL? { urls.thumb.url }
    var displayURL: URL? { urls.display.url }
    var fullURL: URL? { urls.full?.url }
}
