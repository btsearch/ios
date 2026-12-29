import Foundation

extension String {
    static let missingValue = "–"

    var digitsOnly: String { filter { $0.isASCII && $0.isNumber } }

    var nonBlankValue: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    var nonBlankOriginal: String? { nonBlankValue == nil ? nil : self }

    var apiSearchText: String { String(trimmingCharacters(in: .whitespaces).prefix(500)) }

    var urlPathSegment: String {
        addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? self
    }
}
