import Foundation

struct UploadLink: Decodable, Hashable, Sendable {
    let path: String
    let url: URL?

    init(from decoder: Decoder) throws {
        path = try decoder.singleValueContainer().decode(String.self)
        url = (decoder.userInfo[.server] as? Server)?.uploadURL(path)
    }
}
