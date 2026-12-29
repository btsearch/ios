protocol OpenEnum: RawRepresentable<String>, Decodable {
    static var other: Self { get }
}

extension OpenEnum {
    init(from decoder: Decoder) throws {
        self = Self(rawValue: try decoder.singleValueContainer().decode(String.self)) ?? .other
    }
}
