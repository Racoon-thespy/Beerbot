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

    @Test func nextCheckIsTheNextThingThatCanHappen() {
        #expect(Clock.nextCheck(after: 0, dueMinutes: []) == 660)
        #expect(Clock.nextCheck(after: 660, dueMinutes: []) == 840)
        #expect(Clock.nextCheck(after: 660, dueMinutes: [600, 700]) == 700)
        #expect(Clock.nextCheck(after: 1020, dueMinutes: []) == 1440)
    }
}
