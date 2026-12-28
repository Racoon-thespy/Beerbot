import Foundation
import Testing
@testable import BeerbotCore

@Suite struct OrderTests {
    @Test func decisionsThenPinnedThenOldThenNewThenDone() {
        let decision = make("decision", startsOn: dec(21))
        let pinned = Decisions.doToday(make("pinned", startsOn: dec(21)), on: dec(25))
        let old = make("old", startsOn: dec(24))
        let new = make("new", startsOn: dec(25), createdAt: 1)
        let newer = make("newer", startsOn: dec(25), createdAt: 2)
        let finished = make("done", startsOn: dec(21))
        let done = [Completion(key: Planner.key(for: finished, on: dec(25)), day: dec(25), at: Date(timeIntervalSince1970: 0))]
        let tasks = [decision, pinned, old, new, newer, finished]
        for start in tasks.indices {
            let shuffled = Array(tasks[start...] + tasks[..<start])
            for input in [shuffled, shuffled.reversed()] {
                #expect(Planner.today(input, done, on: dec(25)).map(\.task.title)
                    == ["decision", "pinned", "old", "new", "newer", "done"])
            }
        }
    }

    @Test func longRunningDailyDoesNotCountAsOld() {
        let daily = make("daily", repeats: .daily, startsOn: dec(1))
        let old = make("old", startsOn: dec(24))
        let done = (1...24).map { ticked(daily, on: dec($0)) }
        #expect(Planner.today([daily, old], done, on: dec(25)).map(\.task.title) == ["old", "daily"])
    }
}
