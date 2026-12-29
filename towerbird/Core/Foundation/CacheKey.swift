import Foundation

final class CacheKey<Value: Hashable>: NSObject {
    private let value: Value

    init(_ value: Value) { self.value = value }

    override var hash: Int { value.hashValue }
    override func isEqual(_ object: Any?) -> Bool { (object as? CacheKey<Value>)?.value == value }
}
