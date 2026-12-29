import Foundation

enum SelectionSummary {
    static func text(_ items: [String], of total: Int? = nil, none: String = String(localized: "All")) -> String {
        if items.isEmpty || items.count == total { return none }
        if items.count <= 2 { return items.joined(separator: ", ") }
        return items.prefix(2).joined(separator: ", ") + " +\(items.count - 2)"
    }

    @MainActor
    static func operators(_ ids: Set<Int>, catalog: Catalog) -> String {
        text(ids.compactMap { catalog.operatorInfo($0)?.name }.sorted())
    }
}
