import Foundation

enum ListSort: CaseIterable, Identifiable {
    case updated, brand, city

    var id: Self { self }

    var title: String {
        switch self {
        case .updated: String(localized: "Recently updated")
        case .brand: String(localized: "Operator")
        case .city: String(localized: "City")
        }
    }

    @MainActor
    func sorted(_ entries: [ListEntry], catalog: Catalog) -> [ListEntry] {
        switch self {
        case .updated:
            entries.sorted { a, b in
                ComparisonResult(b.changedAt, a.changedAt)
                    .then(Self.compareIdentity(a, b)) == .orderedAscending
            }
        case .brand:
            entries
                .map { (entry: $0, brand: catalog.brand(forOperatorID: $0.operatorId)) }
                .sorted { a, b in
                    ComparisonResult(a.brand.rank, b.brand.rank)
                        .then(Self.compareText(a.brand.displayName, b.brand.displayName))
                        .then(Self.compareText(a.entry.code, b.entry.code))
                        .then(Self.compareIdentity(a.entry, b.entry)) == .orderedAscending
                }
                .map(\.entry)
        case .city:
            entries.sorted { a, b in
                Self.compareText(a.city, b.city)
                    .then(Self.compareText(a.address, b.address))
                    .then(Self.compareIdentity(a, b)) == .orderedAscending
            }
        }
    }

    private static func compareIdentity(_ a: ListEntry, _ b: ListEntry) -> ComparisonResult {
        switch (a, b) {
        case let (.database(x), .database(y)): ComparisonResult(x.id, y.id)
        case let (.register(x), .register(y)): ComparisonResult(x.id, y.id)
        case (.database, .register): .orderedAscending
        case (.register, .database): .orderedDescending
        }
    }

    private static func compareText(_ a: String?, _ b: String?) -> ComparisonResult {
        let a = a?.nonBlankValue ?? ""
        let b = b?.nonBlankValue ?? ""
        if a.isEmpty != b.isEmpty { return a.isEmpty ? .orderedDescending : .orderedAscending }
        return a.localizedStandardCompare(b)
    }
}

private extension ComparisonResult {
    init<T: Comparable>(_ a: T, _ b: T) {
        if a < b {
            self = .orderedAscending
        } else if a > b {
            self = .orderedDescending
        } else {
            self = .orderedSame
        }
    }

    func then(_ next: @autoclosure () -> ComparisonResult) -> ComparisonResult {
        self == .orderedSame ? next() : self
    }
}
