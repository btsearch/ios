import Foundation

enum JSONValue: Decodable, Hashable, Sendable {
    case null
    case bool(Bool)
    case number(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() { self = .null }
        else if let value = try? container.decode(Bool.self) { self = .bool(value) }
        else if let value = try? container.decode(Double.self) { self = .number(value) }
        else if let value = try? container.decode(String.self) { self = .string(value) }
        else if let value = try? container.decode([JSONValue].self) { self = .array(value) }
        else { self = .object(try container.decode([String: JSONValue].self)) }
    }

    subscript(key: String) -> JSONValue? {
        if case let .object(dictionary) = self { return dictionary[key] }
        return nil
    }

    var integer: Int? {
        if case let .number(value) = self { return Int(exactly: value) }
        return nil
    }

    var display: String {
        switch self {
        case .null: return String(localized: "none", comment: "An empty value in a station's change history")
        case let .bool(value): return value ? String(localized: "Yes") : String(localized: "No")
        case let .number(value):
            return integer.map { String($0) } ?? value.formatted(.number.precision(.significantDigits(1...6)).grouping(.never))
        case let .string(value): return value
        case let .array(values): return values.map(\.display).joined(separator: ", ")
        case let .object(dictionary):
            if let name = dictionary["name"] { return name.display }
            return dictionary.keys.sorted().map { "\($0): \(dictionary[$0]?.display ?? "")" }.joined(separator: ", ")
        }
    }
}
