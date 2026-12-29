import Foundation

struct Envelope<T: Decodable>: Decodable {
    let data: T
}

struct Paging: Decodable, Sendable, Hashable {
    let limit: Int?
    let nextCursor: String?
    let total: Int?
}

struct Page<T: Decodable & Sendable>: Decodable, Sendable {
    let data: [T]
    let paging: Paging?
}
