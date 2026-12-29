import Synchronization

extension Task where Failure == Never {
    func value(waitingAtMost limit: Duration) async -> Success? {
        await withCheckedContinuation { continuation in
            let first = FirstResume<Success?>(continuation)
            let timer = Task<Void, Never> {
                try? await Task<Never, Never>.sleep(for: limit)
                first.resume(returning: nil)
            }
            Task<Void, Never> {
                let value = await self.value
                first.resume(returning: value)
                timer.cancel()
            }
        }
    }
}

private final class FirstResume<Value: Sendable>: Sendable {
    private let continuation: Mutex<CheckedContinuation<Value, Never>?>

    init(_ continuation: CheckedContinuation<Value, Never>) {
        self.continuation = Mutex(continuation)
    }

    func resume(returning value: Value) {
        let pending = continuation.withLock { pending in
            defer { pending = nil }
            return pending
        }
        pending?.resume(returning: value)
    }
}
