import Foundation
import Testing
@testable import BeerbotCore

private func jan(_ day: Int) -> Day { Day(2027, 1, day) }

/// The week from Friday 25 to Thursday 31 December 2026.
@Suite struct WeekReportTests {
    private func report(
        _ tasks: [TaskItem], _ done: [Completion] = [], asOf day: Day = jan(1), spills: Int = 0, dropped: [UUID: Day] = [:]
    ) -> WeekReport {
        weekReport(lastDay: dec(31), asOf: day, tasks: tasks, done: done, spills: spills) { dropped[$0.id] }
    }

    @Test func aReportEndsOnThursday() {
        for day in [dec(25), dec(28), dec(31)] { #expect(day.reportEnd == dec(31)) }
        #expect(jan(1).reportEnd == jan(7))
    }

    @Test func onlyTicksOfTheSevenDaysCount() {
        let task = make(repeats: .daily, startsOn: dec(1))
        let r = report([task], [dec(24), dec(25), dec(31), jan(1)].map { ticked(task, on: $0) })
        #expect(r.finished.map(\.day) == [dec(25), dec(31)])
        #expect(r.lastDay == dec(31))
    }

    @Test func finishedTasksAreListedByDayAndTime() {
        let a = make("a", startsOn: dec(28)), b = make("b", startsOn: dec(28)), c = make("c", startsOn: dec(26))
        func tick(_ task: TaskItem, _ day: Day, _ at: Double) -> Completion {
            Completion(key: Planner.key(for: task, on: day), day: day, at: Date(timeIntervalSince1970: at), moves: 1)
        }
        let r = report([a, b, c], [tick(a, dec(28), 20), tick(b, dec(28), 10), tick(c, dec(26), 5)])
        #expect(r.finished.map(\.title) == ["c", "b", "a"])
        #expect(r.finished[0] == .init(taskID: c.id, title: "c", day: dec(26), moves: 1))
    }

    @Test func everyMissedDailyCopyCounts() {
        let task = make("gym", repeats: .daily, startsOn: dec(1))
        let done = [dec(25), dec(26), dec(27)].map { ticked(task, on: $0) }
        let r = report([task], done)
        #expect(r.finished.count == 3 && r.openCount == 4 && r.total == 7)
        #expect(r.open.map(\.title) == ["gym"])
        let monday = report([task], done, asOf: dec(28))
        #expect(monday.openCount == 1 && monday.total == 4)
    }

    @Test func weekdayAndNewDailyTasksHaveNoCopiesOnOtherDays() {
        #expect(report([make(repeats: .weekdays, startsOn: dec(1))]).openCount == 5)
        #expect(report([make(repeats: .daily, startsOn: dec(30))]).openCount == 2)
    }

    @Test func openIsWhatWasOpenOnThursdayEvening() {
        let old = make("old", startsOn: dec(20)), later = make("later", startsOn: jan(4))
        let tuesday = make("tuesday", startsOn: dec(28)), after = make("after", startsOn: dec(28)), late = make("late", startsOn: dec(28))
        let r = report(
            [old, later, tuesday, after, late, make("weekly", repeats: .weekly, startsOn: dec(1))],
            [ticked(late, on: jan(1))].map { Completion(key: OccurrenceKey(taskID: $0.key.taskID, period: dec(28)), day: $0.day, at: $0.at) },
            asOf: jan(4), dropped: [tuesday.id: dec(29), after.id: jan(2)])
        #expect(Set(r.open.map(\.title)) == ["old", "after", "late", "weekly"])
        #expect(r.openCount == 4 && r.dropped == 1 && r.finished.isEmpty)
    }

    @Test func dropsOfOtherWeeksAreNotCounted() {
        let task = make(startsOn: dec(20))
        let r = report([task], dropped: [task.id: dec(24)])
        #expect(r.dropped == 0 && r.isEmpty)
    }

    @Test func theBestDayIsTheEarliestOnATie() {
        let tasks = (0..<5).map { make("\($0)", startsOn: dec(20)) }
        func tick(_ i: Int, _ day: Day) -> Completion {
            Completion(key: Planner.key(for: tasks[i], on: day), day: day, at: Date(timeIntervalSince1970: 0))
        }
        let r = report(tasks, [tick(0, dec(30)), tick(1, dec(30)), tick(2, dec(28)), tick(3, dec(28)), tick(4, dec(25))])
        #expect(r.bestDay?.day == dec(28) && r.bestDay?.count == 2)
        #expect(report(tasks).bestDay == nil)
    }

    @Test func tasksThatKeepGettingMoved() {
        var tasks = [1, 2, 5, 3, 4].map { moves -> TaskItem in
            var task = make("\(moves)", startsOn: moves == 5 ? jan(20) : dec(31))
            task.moveCount = moves
            return task
        }
        #expect(report(tasks).oftenMoved.map(\.title) == ["5", "4", "3"])
        // Finished long ago, finished this week and dropped.
        let old = Completion(key: Planner.key(for: tasks[2], on: dec(2)), day: dec(2), at: Date(timeIntervalSince1970: 0), moves: 5)
        let new = Completion(key: Planner.key(for: tasks[4], on: dec(31)), day: dec(31), at: Date(timeIntervalSince1970: 0), moves: 4)
        #expect(report(tasks, [old, new], dropped: [tasks[3].id: dec(30)]).oftenMoved.map(\.title) == ["4", "2"])
        // A repeating task pays for its moves once, but the tick remembers them.
        tasks = [make("gym", repeats: .weekly, startsOn: dec(1))]
        let gym = Completion(key: Planner.key(for: tasks[0], on: dec(31)), day: dec(31), at: Date(timeIntervalSince1970: 0), moves: 2)
        #expect(report(tasks, [gym]).oftenMoved.map(\.moves) == [2])
    }

    @Test func spillsAreCounted() {
        var beer = BeerLedger()
        let key = OccurrenceKey(taskID: UUID(), period: dec(25))
        beer.spill(key); beer.spill(key)
        #expect(beer.spillCount == 1)
        #expect(report([], spills: 3).spills == 3)
        #expect(report([]).isEmpty && !report([make(startsOn: dec(25))]).isEmpty)
    }

    @Test func aSavedReportReadsTheSame() throws {
        let task = make(repeats: .daily, startsOn: dec(1))
        let r = report([task], [ticked(task, on: dec(26))])
        #expect(try JSONDecoder().decode(WeekReport.self, from: JSONEncoder().encode(r)) == r)
    }
}
