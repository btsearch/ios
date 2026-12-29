import Foundation

struct EstimatedSitesOverflow: Equatable {
    let shown: Int
    let total: Int

    init?(_ pages: [EstimatedSitesPage?]) {
        guard let page = pages.compactMap({ $0 }).first(where: { ($0.total ?? 0) > $0.returned }), let total = page.total else { return nil }
        shown = page.returned
        self.total = total
    }

    var text: String {
        String(localized: "Showing \(shown) of \(total) estimated stations. Zoom in to see all.")
    }
}
