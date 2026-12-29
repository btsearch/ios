import Foundation

@MainActor
enum FormClaims {
    private static var holders: [FormKey: ObjectIdentifier] = [:]
    private static var waiters: [FormKey: [UUID: CheckedContinuation<Bool, Never>]] = [:]
    private static let patience: Duration = .seconds(2)

    static func claim(_ key: FormKey) async -> FormClaim? {
        let deadline = ContinuousClock.now + patience
        while holders[key] != nil {
            guard await waitForRelease(of: key, until: deadline) else { return nil }
        }
        let claim = FormClaim(key: key)
        holders[key] = ObjectIdentifier(claim)
        return claim
    }

    fileprivate static func release(_ key: FormKey, by holder: ObjectIdentifier) {
        guard holders[key] == holder else { return }
        holders[key] = nil
        let ids = waiters[key].map { Array($0.keys) } ?? []
        for id in ids { resume(id, of: key, released: true) }
    }

    private static func waitForRelease(of key: FormKey, until deadline: ContinuousClock.Instant) async -> Bool {
        guard ContinuousClock.now < deadline, !Task.isCancelled else { return false }
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                waiters[key, default: [:]][id] = continuation
                Task {
                    try? await Task.sleep(until: deadline)
                    resume(id, of: key, released: false)
                }
            }
        } onCancel: {
            Task { @MainActor in resume(id, of: key, released: false) }
        }
    }

    private static func resume(_ id: UUID, of key: FormKey, released: Bool) {
        guard let continuation = waiters[key]?.removeValue(forKey: id) else { return }
        continuation.resume(returning: released)
    }
}

final class FormClaim {
    let key: FormKey

    init(key: FormKey) {
        self.key = key
    }

    deinit {
        let key = key
        let holder = ObjectIdentifier(self)
        Task { @MainActor in FormClaims.release(key, by: holder) }
    }
}
