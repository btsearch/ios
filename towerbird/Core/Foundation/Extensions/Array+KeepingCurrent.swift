import Foundation

extension Array {
    func keepingCurrent<ID: Equatable>(_ current: Element?, matching id: (Element) -> ID) -> [Element] {
        guard let current, !contains(where: { id($0) == id(current) }) else { return self }
        return [current] + self
    }
}

extension Array where Element: Equatable {
    func keepingCurrent(_ current: Element?) -> [Element] {
        keepingCurrent(current) { $0 }
    }
}
