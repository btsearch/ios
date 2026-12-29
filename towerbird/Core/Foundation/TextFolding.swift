import Foundation

enum TextFolding {
    static func latin(_ text: String) -> String {
        unstroked(text.folding(options: .diacriticInsensitive, locale: nil))
    }

    static func fold(_ text: String) -> String {
        latin(text).lowercased()
    }

    // Unicode doesn't take ł for an accented l, and every character has to keep its place
    static func unstroked(_ text: String) -> String {
        text.replacingOccurrences(of: "ł", with: "l").replacingOccurrences(of: "Ł", with: "L")
    }
}
