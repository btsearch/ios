import Foundation

struct SearchToken: Identifiable, Hashable, Sendable {
    let key: String
    var values: [String]

    // Changes with the values, so the search field redraws the token
    var id: String { raw }
    var keyword: SearchKeyword? { SearchKeyword.named(key) }
    var label: String { "\(key): \(values.joined(separator: ", "))" }

    var raw: String {
        let value = values.joined(separator: ",")
        guard value.contains(where: { $0.isWhitespace || $0 == "'" || $0 == "\"" }) else { return "\(key):\(value)" }
        return "\(key):\"\(value.replacingOccurrences(of: "\"", with: ""))\""
    }
}
