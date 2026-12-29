import Foundation

extension Bundle {
    var appLanguageCode: String { preferredLocalizations.first ?? "en" }
}
