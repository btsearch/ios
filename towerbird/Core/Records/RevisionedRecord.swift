import Foundation

protocol RevisionedRecord: Identifiable, Hashable {
    var updatedAt: Date? { get }
}

extension RevisionedRecord {
    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id && lhs.updatedAt == rhs.updatedAt }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}
