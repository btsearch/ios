import Foundation

enum DraftKey {
    static func storedCell(_ id: Int) -> String { "cell-\(id)" }
    static func newCell() -> String { "new-\(UUID().uuidString)" }
    static func proposedCell(_ number: Int) -> String { "proposed-\(number)" }
    static func registerCell(group: Int, number: Int) -> String { "register-\(group)-\(number)" }
    static func newSector(_ number: Int) -> String { "s\(number)" }
}
