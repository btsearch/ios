import Foundation

// T-Mobile names sites after the city and ID, but not virtual stations, whose IDs start with N
enum OperatorNameSuggestion {
    private static let tMobilePlmn = "26002"
    private static let virtualStationPrefix = "N"

    static func suggest(primaryPlmn: String?, siteID: String, city: String?, partnerName: String?) -> String? {
        guard primaryPlmn == tMobilePlmn else { return partnerName }
        guard !siteID.isEmpty, !siteID.hasPrefix(virtualStationPrefix), let city, !city.isEmpty else { return nil }
        return "\(normalizedCity(city))_\(siteID)"
    }

    private static func normalizedCity(_ city: String) -> String {
        let head = city.range(of: #"\s-|-\s"#, options: .regularExpression).map { String(city[..<$0.lowerBound]) } ?? city
        return TextFolding.latin(head).filter { !$0.isWhitespace && $0 != "-" }
    }
}
