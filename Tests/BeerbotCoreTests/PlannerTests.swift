import Foundation
import Testing
@testable import BeerbotCore

@Suite struct PlannerTests {
    private func inToday(_ task: TaskItem, _ day: Day, _ done: [Completion] = []) -> Bool {
        !Planner.today([task], done, on: day).isEmpty
    }

    @Test func weeklyShowsInTodayFromThursday() {
        let task = make(repeats: .weekly, startsOn: dec(21))
        #expect(!inToday(task, dec(23)))
        #expect(inToday(task, dec(24)))
        #expect(inToday(task, dec(25)))
        #expect(inToday(task, dec(27)))
        #expect(!inToday(task, dec(28)))
    }

    @Test func aTaskForThisWeekReachesTodayOnThursdayAndNeverRepeats() {
        #expect(Planner.start(inWeekOf: dec(21)) == dec(24))
        #expect(Planner.start(inWeekOf: dec(26)) == dec(26))
        let task = make(startsOn: Planner.start(inWeekOf: dec(21)))
        #expect(!inToday(task, dec(23)) && inToday(task, dec(24)))
        #expect(Planner.week([task], [], on: dec(21)).count == 1)
        #expect(Planner.week([task], [ticked(task, on: dec(24))], on: dec(28)).isEmpty)
    }

    @Test func aTaskForThisMonthReachesTodayForTheLastFiveDays() {
        #expect(Planner.start(inMonthOf: dec(3)) == dec(27))
        #expect(Planner.start(inMonthOf: dec(29)) == dec(29))
        let task = make(startsOn: Planner.start(inMonthOf: dec(3)))
        #expect(!inToday(task, dec(26)) && inToday(task, dec(27)))
        #expect(Planner.month([task], [], on: dec(3)).count == 1)
        #expect(Planner.week([task], [], on: dec(3)).isEmpty)
    }

    @Test func weeklyDoneEarlierThisWeekStaysOutOfToday() {
        let task = make(repeats: .weekly, startsOn: dec(21))
        #expect(!inToday(task, dec(24), [ticked(task, on: dec(22))]))
        #expect(inToday(task, dec(24), [ticked(task, on: dec(24))]))
    }

    @Test func monthlyShowsInTodayForLastFiveDays() {
        let task = make(repeats: .monthly(day: 31), startsOn: dec(1))
        #expect(!inToday(task, dec(26)))
        #expect(inToday(task, dec(27)))
        #expect(inToday(task, dec(31)))
    }

    @Test func monthlyWithADayStaysUntilTheMonthEnds() {
        let task = make(repeats: .monthly(day: 10), startsOn: dec(1))
        #expect(!inToday(task, dec(5)))
        #expect(inToday(task, dec(6)))
        #expect(inToday(task, dec(31)))
        #expect(!inToday(task, Day(2027, 1, 5)))
        #expect(inToday(task, Day(2027, 1, 6)))
    }

    @Test func monthlyCreatedAfterItsDayWaitsForNextMonth() {
        let task = make(repeats: .monthly(day: 10), startsOn: dec(25))
        #expect(!inToday(task, dec(25)))
        #expect(inToday(task, Day(2027, 1, 6)))
    }

    @Test func day31RunsOnLastDayOfShorterMonths() {
        let task = make(repeats: .monthly(day: 31), startsOn: dec(1))
        #expect(!inToday(task, Day(2027, 2, 23)))
        #expect(inToday(task, Day(2027, 2, 24)))
        #expect(inToday(task, Day(2027, 2, 28)))
    }

    @Test func doTodayBringsAnyTaskIntoToday() {
        for task in [
            make(startsOn: Day(2027, 1, 5)),
            make(repeats: .weekly, startsOn: dec(21)),
            make(repeats: .weekly, startsOn: dec(28)),
            make(repeats: .monthly(day: 31), startsOn: dec(1)),
        ] {
            #expect(!inToday(task, dec(22)))
            #expect(inToday(Decisions.doToday(task, on: dec(22)), dec(22)), "\(task.repeats)")
        }
    }

    @Test func aRepeatPulledInStaysUntilItsPeriodEnds() {
        let weekly = Decisions.doToday(make(repeats: .weekly, startsOn: dec(21)), on: dec(21))
        #expect(inToday(weekly, dec(23)))
        #expect(!inToday(weekly, dec(28)))
        let monthly = Decisions.doToday(make(repeats: .monthly(day: 31), startsOn: dec(1)), on: dec(4))
        #expect(inToday(monthly, dec(8)))
        #expect(!inToday(monthly, Day(2027, 1, 4)))
    }

    @Test func aMovedRepeatComesBackOnTheDayChosen() {
        let weekly = Decisions.move(make(repeats: .weekly, startsOn: dec(21)), to: dec(28))
        #expect(!inToday(weekly, dec(25)))
        #expect(inToday(weekly, dec(28)))
        #expect(!inToday(weekly, Day(2027, 1, 4)))
        let monthly = Decisions.move(make(repeats: .monthly(day: 5), startsOn: dec(1)), to: dec(10))
        #expect(!inToday(monthly, dec(9)))
        #expect(inToday(monthly, dec(10)))
        #expect(!Planner.month([monthly], [], on: dec(9)).isEmpty)
    }

    @Test func missedDailyDoesNotPileUp() {
        let task = make(repeats: .daily, startsOn: dec(21))
        let today = Planner.today([task], [], on: dec(23))
        #expect(today.map(\.key) == [OccurrenceKey(taskID: task.id, period: dec(23))])
    }

    @Test func dailyComesBackOpenTheNextDay() {
        let task = make(repeats: .daily, startsOn: dec(21))
        let done = [ticked(task, on: dec(21))]
        #expect(Planner.today([task], done, on: dec(21)).map(\.isDone) == [true])
        #expect(Planner.today([task], done, on: dec(22)).map(\.isDone) == [false])
    }

    @Test func weekdaysSkipsWeekend() {
        let task = make(repeats: .weekdays, startsOn: dec(21))
        #expect(inToday(task, dec(25)))
        #expect(!inToday(task, dec(26)))
    }

    @Test func weekIncludesEveryDailyCopy() {
        let daily = make(repeats: .daily, startsOn: dec(21))
        let weekdays = make(repeats: .weekdays, startsOn: dec(21))
        #expect(Planner.week([daily], [], on: dec(23)).map(\.key.period) == (21...27).map(dec))
        #expect(Planner.week([weekdays], [], on: dec(23)).map(\.key.period) == (21...25).map(dec))
    }

    @Test func dailyAddedMidWeekHasNoEarlierCopies() {
        let task = make(repeats: .daily, startsOn: dec(25))
        #expect(Planner.week([task], [], on: dec(25)).count == 3)
    }

    @Test func monthlyJoinsTheWeekWhenItReachesTodayOrIsTicked() {
        let task = make(repeats: .monthly(day: 31), startsOn: dec(1))
        #expect(Planner.week([task], [], on: dec(26)).isEmpty)
        #expect(Planner.week([task], [], on: dec(27)).count == 1)
        #expect(Planner.week([task], [ticked(task, on: dec(10))], on: dec(10)).map(\.isDone) == [true])
        #expect(Planner.week([task], [ticked(task, on: dec(10))], on: dec(29)).isEmpty)
    }

    @Test func futureTaskWaits() {
        let task = make(startsOn: dec(30))
        #expect(!inToday(task, dec(29)))
        #expect(inToday(task, dec(30)))
        #expect(Planner.week([task], [], on: dec(27)).isEmpty)
        #expect(Planner.week([task], [], on: dec(28)).count == 1)
    }

    @Test func taskTickedAheadOfItsWeekCountsThisWeek() {
        let task = make(startsOn: dec(30))
        let done = [Completion(key: Planner.key(for: task, on: dec(25)), day: dec(25), at: Date(timeIntervalSince1970: 0))]
        #expect(Planner.week([task], done, on: dec(25)).map(\.isDone) == [true])
    }

    @Test func openOneOffCarriesOver() {
        let task = make(startsOn: dec(23))
        #expect(inToday(task, dec(24)))
    }

    @Test func finishedOneOffLeavesTheNextDayButStaysInTheWeek() {
        let task = make(startsOn: dec(23))
        let done = [Completion(key: Planner.key(for: task, on: dec(24)), day: dec(24), at: Date(timeIntervalSince1970: 0))]
        #expect(Planner.today([task], done, on: dec(24)).map(\.isDone) == [true])
        #expect(!inToday(task, dec(25), done))
        #expect(Planner.week([task], done, on: dec(25)).map(\.isDone) == [true])
        #expect(Planner.week([task], done, on: dec(28)).isEmpty)
    }

    @Test func monthHasMonthlyAndOneOffTasksOnly() {
        let tasks = [
            make("rent", repeats: .monthly(day: 31), startsOn: dec(1)),
            make("passport", startsOn: dec(30)),
            make("next year", startsOn: Day(2027, 1, 24)),
            make("gym", repeats: .daily, startsOn: dec(1)),
            make("review", repeats: .weekly, startsOn: dec(1)),
        ]
        #expect(Set(Planner.month(tasks, [], on: dec(10)).map(\.task.title)) == ["rent", "passport"])
    }

    @Test func droppedTaskIsGone() {
        var task = make(startsOn: dec(25))
        task.droppedAt = Date(timeIntervalSince1970: 0)
        #expect(!inToday(task, dec(25)))
        #expect(Planner.week([task], [], on: dec(25)).isEmpty)
        #expect(Planner.month([task], [], on: dec(25)).isEmpty)
    }
}
