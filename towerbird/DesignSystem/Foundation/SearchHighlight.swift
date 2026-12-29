import SwiftUI

enum SearchHighlight {
    static func marked(_ text: String, firstOf candidates: [String], tint: Color? = nil) -> AttributedString {
        marked(AttributedString(text), firstOf: candidates, tint: tint)
    }

    static func marked(_ text: AttributedString, firstOf candidates: [String], tint: Color? = nil) -> AttributedString {
        var result = text
        let searchable = TextFolding.unstroked(String(text.characters))
        for candidate in candidates where !candidate.isEmpty {
            guard let range = searchable.range(of: TextFolding.unstroked(candidate), options: [.caseInsensitive, .diacriticInsensitive]) else { continue }
            let start = result.characters.index(result.startIndex, offsetBy: searchable.distance(from: searchable.startIndex, to: range.lowerBound))
            let end = result.characters.index(start, offsetBy: searchable.distance(from: range.lowerBound, to: range.upperBound))
            result[start..<end].inlinePresentationIntent = .stronglyEmphasized
            if let tint { result[start..<end].foregroundColor = tint }
            break
        }
        return result
    }
}
