import Testing
@testable import towerbird

@MainActor
struct CoalescedTaskTests {
    @MainActor
    private final class Work {
        private(set) var runs: [String] = []
        private(set) var asked = 0
        var isReleased = false
        private let coalesced = CoalescedTask()

        func ask(_ name: String, force: Bool) async {
            asked += 1
            await coalesced.run(force: force) {
                self.runs.append(name)
                while !self.isReleased { await Task.yield() }
            }
        }
    }

    @Test func onlyAForcedCallRunsAgainAfterAnUnforcedOneInProgress() async throws {
        let work = Work()
        let first = Task { await work.ask("first", force: false) }
        try await waitUntil { work.runs == ["first"] }
        let joining = Task { await work.ask("joining", force: false) }
        let forced = Task { await work.ask("forced", force: true) }
        try await waitUntil { work.asked == 3 }
        work.isReleased = true
        await first.value
        await joining.value
        await forced.value

        #expect(work.runs == ["first", "forced"])
    }
}
