@MainActor
final class CoalescedTask {
    private var running: (task: Task<Void, Never>, isForced: Bool)?

    func run(force: Bool, _ work: @escaping @MainActor () async -> Void) async {
        if let running {
            await running.task.value
            if force, !running.isForced { await run(force: true, work) }
            return
        }
        let task = Task {
            await work()
            self.running = nil
        }
        running = (task: task, isForced: force)
        await task.value
    }
}
