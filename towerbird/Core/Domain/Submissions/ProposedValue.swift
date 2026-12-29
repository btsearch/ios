import Foundation

// A missing key means unchanged, so only a present one becomes `set` or `cleared`
enum ProposedValue<Value: Sendable>: Sendable {
    case set(Value)
    case cleared

    init(_ value: Value?) {
        if let value {
            self = .set(value)
        } else {
            self = .cleared
        }
    }

    var value: Value? {
        guard case let .set(value) = self else { return nil }
        return value
    }

    func map<New: Sendable>(_ transform: (Value) -> New) -> ProposedValue<New> {
        switch self {
        case let .set(value): .set(transform(value))
        case .cleared: .cleared
        }
    }
}

extension ProposedValue: Equatable where Value: Equatable {}

struct FieldCodingKey: CodingKey {
    let stringValue: String
    var intValue: Int? { nil }

    init(_ stringValue: String) {
        self.stringValue = stringValue
    }

    init?(stringValue: String) {
        self.stringValue = stringValue
    }

    init?(intValue: Int) {
        return nil
    }
}

extension KeyedDecodingContainer {
    func decodeProposed<Value: Decodable & Sendable>(_ type: Value.Type, forKey key: Key) throws -> ProposedValue<Value>? {
        guard contains(key) else { return nil }
        if try decodeNil(forKey: key) { return .cleared }
        return .set(try decode(Value.self, forKey: key))
    }
}

extension KeyedEncodingContainer {
    mutating func encodeIfChanged<Value: Encodable & Sendable>(_ change: ProposedValue<Value>?, forKey key: Key) throws {
        switch change {
        case nil:
            break
        case let .set(value)?:
            try encode(value, forKey: key)
        case .cleared?:
            try encodeNil(forKey: key)
        }
    }
}
