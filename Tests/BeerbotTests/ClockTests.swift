import BeerbotCore
import Foundation
import Testing
@testable import Beerbot

@MainActor @Suite struct ClockTests {
    /// Runs a check at each time and returns the reminders that fired.
    private func fired(_ w: World, _ clock: Clock, _ times: [(Int, Int)], on day: Day = dec(25)) throws -> [ReminderSlot] {
        var slots: [ReminderSlot] = []
        clock.onReminder = { slots.append($0) }
        for (hour, minute) in times {
            w.set(day, hour, minute)
            try clock.check()
        }
        return slots
    }

    /// One task waiting for a decision, and a mug at 0.5 on Friday 25 December.
    private func waiting() throws -> (World, Clock) {
        let w = try World(dec(25), 9)
        try w.add("old", day: dec(21)); try w.add("a")
        try w.model.toggle(w.item("a"))
        return (w, Clock(model: w.model, store: w.store))
    }

    @Test func eachSlotFiresOnceAndOnlyTheLastSpills() throws {
        let (w, clock) = try waiting()
        #expect(try fired(w, clock, [(10, 59), (11, 0), (11, 1), (14, 0), (14, 3)]) == [.morning, .afternoon])
        #expect(isClose(w.model.mugLevel, 0.5))
        #expect(try fired(w, clock, [(17, 0), (17, 1), (18, 0)]) == [.spill])
        #expect(isClose(w.model.mugLevel, 0.425))
        #expect(w.model.mood == .imFine)
    }

    @Test func nothingWaitingNothingFires() throws {
        let w = try World(dec(25), 9)
        try w.add("a")
        #expect(try fired(w, Clock(model: w.model, store: w.store), [(11, 0), (14, 0), (17, 0)]).isEmpty)
    }

    @Test func quietOnSaturday() throws {
        let (w, clock) = try waiting()
        #expect(try fired(w, clock, [(11, 0), (14, 0), (17, 0)], on: dec(26)).isEmpty)
        #expect(w.model.mood != .imFine)
    }

    @Test func sleepingThroughFiveSkipsTheSpill() throws {
        let (w, clock) = try waiting()
        #expect(try fired(w, clock, [(17, 20)]).isEmpty)
        #expect(isClose(w.model.mugLevel, 0.5))
    }

    @Test func decidingJustInTimeSavesTheBeer() throws {
        let (w, clock) = try waiting()
        w.set(dec(25), 16, 59)
        try w.model.doToday(w.item("old").task.id)
        #expect(try fired(w, clock, [(17, 0)]).isEmpty)
        #expect(isClose(w.model.mugLevel, 0.5))
    }

    @Test func restartDoesNotSpillAgain() throws {
        let (w, clock) = try waiting()
        _ = try fired(w, clock, [(17, 0)])
        try w.restart()
        #expect(try fired(w, Clock(model: w.model, store: w.store), [(17, 2)]).isEmpty)
        #expect(isClose(w.model.mugLevel, 0.425))
    }

    @Test func firesAgainTheNextWorkday() throws {
        let (w, clock) = try waiting()
        _ = try fired(w, clock, [(11, 0)])
        #expect(try fired(w, clock, [(11, 0)], on: dec(28)) == [.morning])
    }

    // MARK: Five hours later

    /// Runs a check at each time and returns the tasks he came out for.
    private func nudged(_ w: World, _ clock: Clock, _ times: [(Int, Int)], on day: Day = dec(25)) throws -> [[String]] {
        var found: [[String]] = []
        clock.onNudge = { found.append($0) }
        for (hour, minute) in times {
            w.set(day, hour, minute)
            try clock.check()
        }
        return found
    }

    @Test func aTaskStillOpenAfterFiveHoursBringsHimOutOnce() throws {
        let w = try World(dec(25), 13)
        try w.add("a")
        let clock = Clock(model: w.model, store: w.store)
        #expect(try nudged(w, clock, [(17, 59), (18, 0), (18, 1), (20, 0)]) == [["a"]])
        try w.restart()
        #expect(try nudged(w, Clock(model: w.model, store: w.store), [(20, 1)]).isEmpty)
        #expect(try nudged(w, clock, [(9, 0), (18, 0)], on: dec(26)).isEmpty)
    }

    @Test func aFinishedTaskIsLeftInPeace() throws {
        let w = try World(dec(25), 13)
        try w.add("a")
        try w.model.toggle(w.item("a"))
        #expect(try nudged(w, Clock(model: w.model, store: w.store), [(18, 0)]).isEmpty)
    }

    @Test func aNudgeMissedDuringSleepComesOnWakingButNotAtNight() throws {
        let w = try World(dec(25), 13)
        try w.add("a")
        let clock = Clock(model: w.model, store: w.store)
        #expect(try nudged(w, clock, [(22, 0), (23, 30)]).isEmpty)
        // Saturday too: he was asked to.
        #expect(try nudged(w, clock, [(8, 59), (10, 15)], on: dec(26)) == [["a"]])
    }

    @Test func tasksDueTogetherShareOneVisit() throws {
        let w = try World(dec(25), 13)
        try w.add("a"); try w.add("b")
        #expect(try nudged(w, Clock(model: w.model, store: w.store), [(18, 1)]) == [["a", "b"]])
    }

    @Test func aDailyTaskIsNudgedEveryDay() throws {
        let w = try World(dec(25), 13)
        try w.add("a", repeats: .daily)
        let clock = Clock(model: w.model, store: w.store)
        #expect(try nudged(w, clock, [(18, 0)]) == [["a"]])
        #expect(try nudged(w, clock, [(17, 0), (18, 0), (18, 5)], on: dec(26)) == [["a"]])
    }

    @Test func aDecisionGoesFirstAndTheNudgeAMinuteLater() throws {
        let (w, clock) = try waiting()
        try w.add("new")
        #expect(try nudged(w, clock, [(14, 0)]).isEmpty)
        #expect(w.model.wakeMinutes(nudged: [:]).contains(14 * 60 + 1))
        #expect(try nudged(w, clock, [(14, 1)]) == [["new"]])
    }

    @Test func theClockWakesUpForIt() throws {
        let w = try World(dec(25), 13)
        try w.add("a")
        #expect(w.model.wakeMinutes(nudged: [:]) == [18 * 60])
        w.set(dec(25), 22, 30)
        #expect(w.model.wakeMinutes(nudged: [:]).isEmpty)
    }

    @Test func nextCheckIsTheNextThingThatCanHappen() {
        #expect(Clock.nextCheck(after: 0, dueMinutes: []) == 660)
        #expect(Clock.nextCheck(after: 660, dueMinutes: []) == 840)
        #expect(Clock.nextCheck(after: 660, dueMinutes: [600, 700]) == 700)
        #expect(Clock.nextCheck(after: 1020, dueMinutes: []) == 1440)
    }

    @Test func heWaitsUntilHeCanBeSeen() throws {
        let w = try World(dec(25), 13)
        try w.add("a")
        let clock = Clock(model: w.model, store: w.store)
        var isLocked = true
        clock.canBeSeen = { !isLocked }
        #expect(try nudged(w, clock, [(18, 0), (18, 30)]).isEmpty)
        // Nothing to wake up for until the screen is unlocked, which is a check of its own.
        #expect(clock.nextMinute == 1440)
        isLocked = false
        #expect(clock.nextMinute == 18 * 60 + 31)
        #expect(try nudged(w, clock, [(18, 40)]) == [["a"]])
    }

    @Test func aTaskForThisWeekOrMonthIsLeftInPeaceEvenLateInIt() throws {
        // Thursday 31 December: the week and the month both start showing it at once.
        let w = try World(dec(31), 9)
        for tab in [ListState.Tab.week, .month] {
            let box = QuickAddModel(app: w.model)
            box.tab = tab
            box.text = "for the \(tab)"
            #expect(box.save())
        }
        let typed = QuickAddModel(app: w.model)
        typed.tab = .week
        typed.text = "typed today"
        #expect(typed.save())
        #expect(w.model.today.count == 3)
        #expect(try nudged(w, Clock(model: w.model, store: w.store), [(14, 0)], on: dec(31)) == [["typed"]])
        try w.restart()
        #expect(try nudged(w, Clock(model: w.model, store: w.store), [(14, 5)], on: dec(31)).isEmpty)
    }

    // MARK: Sharing the screen

    /// Added on Monday, so it needs a decision on Thursday.
    private func worldWithADecision() throws -> World {
        let w = try World(dec(28))
        try w.add("old")
        w.set(dec(31), 10)
        try w.model.refresh()
        return w
    }

    @Test func heStaysAwayWhileTheScreenIsShared() throws {
        let w = try World(dec(31), 13)
        try w.add("a")
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(18, 0), (21, 0), (21, 30)]).isEmpty)
        // Nobody tells him when the sharing stops, so he looks every minute.
        #expect(clock.nextMinute == 21 * 60 + 31)
        isShared = false
        #expect(try visits(w, clock, [(21, 31), (21, 32), (21, 33)]) == ["report 2026-12-31", "nudge a"])
    }

    @Test func aReminderWaitsForTheEndOfTheCall() throws {
        let w = try worldWithADecision()
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(11, 0), (11, 30)]).isEmpty)
        #expect(clock.nextMinute == 691)
        isShared = false
        #expect(try visits(w, clock, [(11, 45), (11, 46)]) == ["morning"])
        #expect(clock.nextMinute == 840)
    }

    @Test func onlyTheLastOfTheRemindersThatWaitedComes() throws {
        let w = try worldWithADecision()
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(11, 0), (14, 0)]).isEmpty)
        isShared = false
        #expect(try visits(w, clock, [(14, 40), (14, 41)]) == ["afternoon"])
    }

    @Test func nothingSpillsDuringTheCall() throws {
        let w = try worldWithADecision()
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(17, 0), (17, 20)]).isEmpty)
        #expect(w.model.mugLevel == 1)
        isShared = false
        #expect(try visits(w, clock, [(17, 30), (17, 31)]) == ["spill"])
        #expect(abs(w.model.mugLevel - 0.85) < 0.001)
    }

    @Test func aDecisionMadeDuringTheCallSavesTheBeer() throws {
        let w = try worldWithADecision()
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(17, 0)]).isEmpty)
        try w.model.move(w.item("old").task.id, to: Day(2027, 1, 4))
        isShared = false
        #expect(try visits(w, clock, [(17, 30)]).isEmpty)
        #expect(w.model.mugLevel == 1)
    }

    @Test func aReminderDoesNotWaitOvernight() throws {
        let w = try worldWithADecision()
        let clock = Clock(model: w.model, store: w.store)
        var isShared = true
        clock.isScreenShared = { isShared }
        #expect(try visits(w, clock, [(17, 0), (23, 59)]).isEmpty)
        isShared = false
        #expect(try visits(w, clock, [(0, 5), (8, 0)], on: Day(2027, 1, 1)).isEmpty)
    }

    // MARK: Thursday evening

    /// Runs a check at each time and returns everything he came out for.
    private func visits(_ w: World, _ clock: Clock, _ times: [(Int, Int)], on day: Day = dec(31)) throws -> [String] {
        var found: [String] = []
        clock.onReminder = { found.append("\($0)") }
        clock.onReport = { found.append("report \($0.iso)") }
        clock.onNudge = { found.append("nudge " + $0.joined(separator: " ")) }
        for (hour, minute) in times {
            w.set(day, hour, minute)
            try clock.check()
        }
        return found
    }

    @Test func theReportComesOnceOnThursdayEvening() throws {
        let w = try World(dec(28))
        try w.add("a")
        try w.model.toggle(w.item("a"))
        let clock = Clock(model: w.model, store: w.store)
        #expect(try visits(w, clock, [(20, 59), (21, 0), (21, 1)]) == ["report 2026-12-31"])
        try w.restart()
        let again = Clock(model: w.model, store: w.store)
        #expect(try visits(w, again, [(21, 30)]).isEmpty)
        #expect(try visits(w, again, [(9, 0)], on: Day(2027, 1, 1)).isEmpty)
    }

    @Test func aMissedReportComesTheNextMorning() throws {
        let w = try World(dec(28))
        try w.add("a")
        try w.model.toggle(w.item("a"))
        let clock = Clock(model: w.model, store: w.store)
        clock.canBeSeen = { false }
        #expect(try visits(w, clock, [(21, 0)]).isEmpty)
        clock.canBeSeen = { true }
        w.set(Day(2027, 1, 1), 0)
        try w.model.refresh()
        #expect(clock.nextMinute == 540)
        #expect(try visits(w, clock, [(8, 59), (9, 0), (9, 1)], on: Day(2027, 1, 1)) == ["report 2026-12-31"])
    }

    @Test func anEmptyWeekBringsNobodyOut() throws {
        let w = try World(dec(28))
        try w.add("later", day: Day(2027, 1, 20))
        let clock = Clock(model: w.model, store: w.store)
        #expect(try visits(w, clock, [(21, 0), (21, 1)]).isEmpty)
        // And he does not keep looking.
        #expect(clock.nextMinute == 1440)
    }

    @Test func theReportGoesBeforeTheNudge() throws {
        let w = try World(dec(31), 16)
        try w.add("a")
        let clock = Clock(model: w.model, store: w.store)
        #expect(try visits(w, clock, [(21, 0)]) == ["report 2026-12-31"])
        #expect(clock.nextMinute == 21 * 60 + 1)
        #expect(try visits(w, clock, [(21, 1), (21, 2)]) == ["nudge a"])
    }

    @Test func theClockWakesUpForTheReport() throws {
        let w = try World(dec(31), 17, 30)
        #expect(Clock(model: w.model, store: w.store).nextMinute == 21 * 60)
        w.set(dec(30), 17, 30)
        try w.model.refresh()
        #expect(Clock(model: w.model, store: w.store).nextMinute == 1440)
    }
}
