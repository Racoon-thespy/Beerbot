import Foundation
import Testing
@testable import BeerbotCore

/// Five hours after a task was added.
@Suite struct NudgeTests {
    private func minute(_ task: TaskItem, _ hour: Int, _ minute: Int = 0, added: Day = dec(21), on day: Day = dec(21)) -> Int? {
        nudgeMinute(for: task, addedOn: added, at: hour * 60 + minute, on: day)
    }

    @Test func fiveHoursAfterItWasAdded() {
        #expect(minute(make(startsOn: dec(21)), 13) == 18 * 60)
        #expect(minute(make(startsOn: dec(21)), 10, 20) == 15 * 60 + 20)
        #expect(minute(make(startsOn: dec(21)), 2) == 9 * 60)
    }

    @Test func fromTenAtNightItWaitsForTheMorning() {
        let task = make(startsOn: dec(21))
        #expect(minute(task, 16, 59) == 21 * 60 + 59)
        #expect(minute(task, 17) == nil)
        #expect(minute(task, 17, on: dec(22)) == 9 * 60)
    }

    @Test func dailyTasksKeepTheirTimeEveryDay() {
        let task = make(repeats: .daily, startsOn: dec(21))
        #expect(minute(task, 13) == 18 * 60)
        #expect(minute(task, 13, on: dec(23)) == 18 * 60)
        #expect(minute(task, 20) == nil)
        #expect(minute(task, 20, on: dec(22)) == 21 * 60)
    }

    @Test func onlyTasksMeantForTheDayTheyWereAdded() {
        #expect(minute(make(startsOn: dec(24)), 13, on: dec(24)) == nil)
        #expect(minute(make(repeats: .weekly, startsOn: dec(21)), 13, on: dec(24)) == nil)
        #expect(minute(make(repeats: .monthly(day: 31), startsOn: dec(21)), 13, on: dec(28)) == nil)
    }
}
