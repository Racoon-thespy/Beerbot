import Foundation
import Testing
@testable import BeerbotCore

@Suite struct DecisionTests {
    @Test func fridayTaskGoesFlatOnWednesday() {
        let task = make(startsOn: dec(25))
        #expect(!Decisions.isNeeded(task, [], on: dec(29)))
        #expect(Decisions.isNeeded(task, [], on: dec(30)))
        #expect(Planner.today([task], [], on: dec(30)).map(\.needsDecision) == [true])
    }

    @Test func finishedTaskNeedsNoDecision() {
        let task = make(startsOn: dec(21))
        #expect(!Decisions.isNeeded(task, [ticked(task, on: dec(25))], on: dec(25)))
    }

    @Test func doTodayHoldsUntilTheNextWorkday() {
        let task = Decisions.doToday(make(startsOn: dec(21)), on: dec(25))
        #expect(!Decisions.isNeeded(task, [], on: dec(25)))
        #expect(!Decisions.isNeeded(task, [], on: dec(26)))
        #expect(Decisions.isNeeded(task, [], on: dec(28)))
    }

    @Test func moveRestartsAgeAndCounts() {
        let pinned = Decisions.doToday(make(startsOn: dec(25)), on: dec(30))
        let task = Decisions.move(pinned, to: Day(2027, 1, 5))
        #expect(Decisions.age(of: task, on: Day(2027, 1, 5)) == 0)
        #expect(task.moveCount == 1)
        #expect(task.pinnedOn == nil)
        #expect(Decisions.move(task, to: Day(2027, 1, 6)).moveCount == 2)
    }

    @Test func undoDropKeepsAge() {
        let task = make(startsOn: dec(21))
        let dropped = Decisions.drop(task, at: Date(timeIntervalSince1970: 5))
        #expect(dropped.droppedAt != nil)
        #expect(Decisions.undoDrop(dropped) == task)
    }

    @Test func threeMissedDailiesNeedADecision() {
        let task = make(repeats: .daily, startsOn: dec(21))
        #expect(Decisions.misses(of: task, [], on: dec(23)) == 2)
        #expect(!Decisions.isNeeded(task, [], on: dec(23)))
        #expect(Decisions.isNeeded(task, [], on: dec(24)))
    }

    @Test func aTickResetsTheMisses() {
        let task = make(repeats: .daily, startsOn: dec(21))
        #expect(Decisions.misses(of: task, [ticked(task, on: dec(22))], on: dec(24)) == 1)
    }

    @Test func weekendMissesDoNotCount() {
        let task = make(repeats: .daily, startsOn: dec(25))
        #expect(Decisions.misses(of: task, [], on: dec(28)) == 1)
    }

    @Test func doTodayClearsTheMisses() {
        let task = Decisions.doToday(make(repeats: .daily, startsOn: dec(21)), on: dec(24))
        #expect(!Decisions.isNeeded(task, [], on: dec(24)))
        #expect(!Decisions.isNeeded(task, [], on: dec(25)))
    }

    @Test func weeklyAndMonthlyTasksNeverAge() {
        #expect(!Decisions.isNeeded(make(repeats: .weekly, startsOn: dec(1)), [], on: dec(25)))
        #expect(!Decisions.isNeeded(make(repeats: .monthly(day: 31), startsOn: dec(1)), [], on: dec(31)))
    }

    @Test func onlyTodaysCopyInTheWeekNeedsADecision() {
        let task = make(repeats: .daily, startsOn: dec(21))
        let waiting = Planner.week([task], [], on: dec(24)).filter(\.needsDecision)
        #expect(waiting.map(\.key.period) == [dec(24)])
    }
}
