import Foundation

@MainActor
final class ExpiringCache<Key: Hashable & Sendable, Value: Sendable> {
    private struct Entry {
        let value: Value
        let fetchedAt: Date
    }

    private let lifetime: TimeInterval
    private let fetch: @Sendable (Key) async throws -> Value
    private var entries: [Key: Entry] = [:]
    private var requests: [Key: Task<Value, Error>] = [:]
    private var generation = 0

    init(lifetime: TimeInterval, fetch: @escaping @Sendable (Key) async throws -> Value) {
        self.lifetime = lifetime
        self.fetch = fetch
    }

    func cachedValue(for id: Key) -> Value? {
        guard let entry = entries[id], !isExpired(entry) else { return nil }
        return entry.value
    }

    func value(for id: Key) async throws -> Value {
        if let cached = cachedValue(for: id) { return cached }
        let request = requests[id] ?? startRequest(for: id)
        let askedIn = generation
        let result = await request.result
        guard askedIn == generation else {
            try Task.checkCancellation()
            return try await value(for: id)
        }
        let isCurrent = requests[id] == request
        if isCurrent { requests[id] = nil }
        let value = try result.get()
        if isCurrent { store(value, for: id) }
        try Task.checkCancellation()
        return value
    }

    func store(_ value: Value, for id: Key) {
        entries = entries.filter { !isExpired($0.value) }
        entries[id] = Entry(value: value, fetchedAt: .now)
    }

    func remove(_ id: Key) {
        entries[id] = nil
        requests[id] = nil
    }

    func removeAll() {
        entries = [:]
        requests = [:]
    }

    // Callers still waiting get a fresh answer, not the old one
    func startOver() {
        generation += 1
        removeAll()
    }

    private func startRequest(for id: Key) -> Task<Value, Error> {
        let fetch = fetch
        let request = Task { try await fetch(id) }
        requests[id] = request
        return request
    }

    private func isExpired(_ entry: Entry) -> Bool {
        Date.now.timeIntervalSince(entry.fetchedAt) >= lifetime
    }
}
