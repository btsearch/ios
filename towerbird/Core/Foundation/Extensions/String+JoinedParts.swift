import Foundation

extension String {
    static let gap = "\u{2003}"

    var spokenWithCommas: String { replacingOccurrences(of: Self.gap, with: ", ") }

    static func gapJoined(_ parts: [String?]) -> String { joined(parts, by: gap) }

    static func gapJoined(_ parts: String?...) -> String { joined(parts, by: gap) }

    static func commaJoined(_ parts: [String?]) -> String { joined(parts, by: ", ") }

    static func commaJoined(_ parts: String?...) -> String { joined(parts, by: ", ") }

    private static func joined(_ parts: [String?], by separator: String) -> String {
        parts.compactMap { $0?.nonBlankValue }.joined(separator: separator)
    }
}

extension AttributedString {
    var spokenWithCommas: String { String(characters).spokenWithCommas }

    static func gapJoined(_ parts: [AttributedString?]) -> AttributedString {
        var line = AttributedString()
        for part in parts {
            guard let part, !part.characters.isEmpty else { continue }
            if !line.characters.isEmpty { line += AttributedString(String.gap) }
            line += part
        }
        return line
    }
}
