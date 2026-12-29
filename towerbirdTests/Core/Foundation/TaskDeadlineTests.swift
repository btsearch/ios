import Foundation
import Testing
@testable import towerbird

struct TaskDeadlineTests {
    @Test
    func aTaskThatOutlivesTheLimitIsGivenUpOn() async {
        let slow = Task { () -> Int in
            try? await Task.sleep(for: .seconds(30))
            return 1
        }
        defer { slow.cancel() }
        let clock = ContinuousClock()
        let start = clock.now

        let value = await slow.value(waitingAtMost: .milliseconds(50))

        #expect(value == nil)
        #expect(clock.now - start < .seconds(10))
    }

    @Test
    func aTaskThatFinishesInTimeGivesItsValue() async {
        let quick = Task { 7 }
        #expect(await quick.value(waitingAtMost: .seconds(10)) == 7)
    }
}
