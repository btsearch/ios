import SwiftUI

enum HistoryCategory: CaseIterable {
    case cells, details, location, photos

    init?(kind: HistoryChange.Kind) {
        switch kind {
        case .cells, .sectors: self = .cells
        case .station, .identifiers, .backhaul: self = .details
        case .location: self = .location
        case .photos: self = .photos
        case .other: return nil
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .cells: "Cells"
        case .details: "Details"
        case .location: "Location"
        case .photos: "Photos"
        }
    }

    static func present(in items: [HistoryItem]) -> [HistoryCategory] {
        let present = Set(items.flatMap { $0.changes.compactMap { HistoryCategory(kind: $0.kind) } })
        return allCases.filter(present.contains)
    }
}

struct HistoryEntry: Identifiable {
    let id: String
    let item: HistoryItem
    let changes: [HistoryChange]

    var isRevert: Bool { item.isRevert == true }
    var kind: HistoryChange.Kind { changes.first?.kind ?? .other }
    var action: HistoryChange.Action { changes.first?.action ?? .update }

    func belongs(to category: HistoryCategory?) -> Bool {
        guard let category else { return true }
        return changes.contains { HistoryCategory(kind: $0.kind) == category }
    }
}

struct HistoryDay {
    let day: Date
    var entries: [HistoryEntry]

    static func group(_ items: [HistoryItem], filter: HistoryCategory?, calendar: Calendar = .current) -> [HistoryDay] {
        var result: [HistoryDay] = []
        for item in items {
            let day = calendar.startOfDay(for: item.createdAt)
            let entries: [HistoryEntry] = item.isRevert == true
                ? [HistoryEntry(id: "\(item.id)", item: item, changes: item.changes)]
                : item.changes.enumerated().map { HistoryEntry(id: "\(item.id)-\($0.offset)", item: item, changes: [$0.element]) }
            let shown = entries.filter { $0.belongs(to: filter) }
            guard !shown.isEmpty else { continue }
            if let last = result.indices.last, result[last].day == day {
                result[last].entries += shown
            } else {
                result.append(HistoryDay(day: day, entries: shown))
            }
        }
        return result
    }
}
