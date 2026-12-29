import Foundation

struct RecentCache<Key: Hashable, Value> {
    private struct Entry {
        let value: Value
        let date: Date
    }

    private var entries: [Key: Entry] = [:]
    private var order: [Key] = []
    private let lifetime: TimeInterval
    private let capacity: Int

    init(lifetime: TimeInterval, capacity: Int) {
        self.lifetime = lifetime
        self.capacity = capacity
    }

    func value(for key: Key) -> Value? {
        guard let entry = entries[key], isFresh(entry) else { return nil }
        return entry.value
    }

    func newest(where matches: (Key, Value) -> Bool) -> Value? {
        for key in order.reversed() {
            guard let entry = entries[key], isFresh(entry), matches(key, entry.value) else { continue }
            return entry.value
        }
        return nil
    }

    mutating func remember(_ value: Value, for key: Key) {
        entries = entries.filter { isFresh($0.value) }
        order.removeAll { entries[$0] == nil || $0 == key }
        entries[key] = Entry(value: value, date: .now)
        order.append(key)
        while order.count > capacity {
            entries[order.removeFirst()] = nil
        }
    }

    mutating func forget(where shouldForget: (Key) -> Bool = { _ in true }) {
        entries = entries.filter { !shouldForget($0.key) }
        order.removeAll(where: shouldForget)
    }

    private func isFresh(_ entry: Entry) -> Bool {
        Date.now.timeIntervalSince(entry.date) < lifetime
    }
}
