import Foundation

extension String {
    // The server counts UTF-16 units, so an emoji takes two
    func limited(toUTF16 maxUnits: Int) -> String {
        var units = 0
        return String(prefix { character in
            units += character.utf16.count
            return units <= maxUnits
        })
    }
}
