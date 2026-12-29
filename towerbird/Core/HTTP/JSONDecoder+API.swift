import Foundation

extension CodingUserInfoKey {
    static let server = CodingUserInfoKey(rawValue: "server")!
}

extension JSONDecoder {
    static let api: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            guard let date = APIDate.parse(string) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Unrecognised date \(string)")
            }
            return date
        }
        return decoder
    }()

    static func api(for server: Server) -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = api.dateDecodingStrategy
        decoder.userInfo[.server] = server
        return decoder
    }
}
