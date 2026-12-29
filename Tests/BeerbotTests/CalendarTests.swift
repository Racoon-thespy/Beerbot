import BeerbotCore
import BeerbotStore
import EventKit
import Foundation
import Testing
@testable import Beerbot

@MainActor private final class FakeCalendar: CalendarSource {
    var allowed = true
    var events: [CalendarEvent] = []
    var hasAccess: Bool { allowed }
    func requestAccess() async -> Bool { allowed }
    /// What the calendar's server has, until somebody asks for it.
    var waiting: [CalendarEvent]?
    func fetchNews() {
        guard let new = waiting else { return }
        (events, waiting) = (new, nil)
    }
    func events(on day: Day, in tz: TimeZone) -> [CalendarEvent] {
        allowed ? events.filter { Day($0.start, in: tz) == day } : []
    }
}

@MainActor @Suite struct CalendarTests {
    private let calendar = FakeCalendar()

    private func world() throws -> World { try World(dec(24), 9, calendar: calendar) }

    private func event(_ w: World, _ id: String, _ day: Day = dec(24), hour: Int = 11, repeating: Bool = false) -> CalendarEvent {
        let start = w.moment(day, hour), end = w.moment(day, hour + 1)
        return CalendarEvent(id: id, title: "Event \(id)", start: start, end: end, isAllDay: false, isRepeating: repeating)
    }

    @Test func anEventMovedToTomorrowLeavesToday() throws {
        let w = try world()
        calendar.events = [event(w, "a")]
        try w.model.refresh()
        calendar.waiting = [event(w, "a", dec(25), hour: 16)]
        w.model.fetchCalendarNews()
        try w.model.refresh()
        #expect(w.model.events.isEmpty)
        w.set(dec(25), 9)
        try w.model.refresh()
        #expect(w.model.events.map(\.id) == ["a"])
    }

    @Test func nothingIsFetchedWithoutPermission() throws {
        let w = try world()
        calendar.allowed = false
        calendar.waiting = []
        w.model.fetchCalendarNews()
        #expect(calendar.waiting != nil)
    }

    @Test func acceptMakesATaskNotADoneTask() throws {
        let w = try world()
        calendar.events = [event(w, "a"), event(w, "b", hour: 15)]
        try w.model.refresh()
        #expect(w.model.events.map(\.id) == ["a", "b"])
        try w.model.accept(w.model.events[0])
        #expect(w.model.today.map(\.task.title) == ["Event a"])
        #expect(w.model.today[0].task.dueMinute == 660)
        #expect(!w.model.today[0].isDone)
        #expect(w.model.events.map(\.id) == ["b"])
        #expect(w.model.mugLevel == 1)
    }

    @Test func acceptingTwiceMakesOneTask() throws {
        let w = try world()
        calendar.events = [event(w, "a")]
        try w.model.refresh()
        let e = w.model.events[0]
        try w.model.accept(e); try w.model.accept(e)
        #expect(w.model.today.count == 1)
    }

    @Test func allDayEventHasNoTime() throws {
        let w = try world()
        var e = event(w, "a")
        e.isAllDay = true
        calendar.events = [e]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        #expect(w.model.today[0].task.dueMinute == nil)
    }

    @Test func repeatingEventIsRemembered() throws {
        let w = try world()
        calendar.events = [event(w, "r", repeating: true), event(w, "r", dec(25), repeating: true), event(w, "once"), event(w, "once2", dec(25))]
        try w.model.refresh()
        try w.model.accept(w.model.events.first { $0.id == "r" }!)
        try w.model.accept(w.model.events.first { $0.id == "once" }!)
        try w.model.toggle(w.item("Event r"))
        w.set(dec(25), 9)
        try w.model.refresh(); try w.model.refresh()
        try w.restart()
        #expect(w.model.today.filter { $0.task.title == "Event r" }.map(\.isDone) == [false])
        #expect(w.model.events.map(\.id) == ["once2"])
    }

    @Test func droppingARepeatForgetsIt() throws {
        let w = try world()
        calendar.events = [event(w, "r", repeating: true), event(w, "r", dec(25), repeating: true)]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        try w.model.drop(w.item("Event r").task.id)
        #expect(w.model.today.isEmpty)
        #expect(w.model.events.isEmpty)
        w.set(dec(25), 9)
        try w.model.refresh()
        #expect(w.model.today.isEmpty)
        #expect(w.model.events.count == 1)
    }

    @Test func droppingAMovedRepeatForgetsItToo() throws {
        let w = try world()
        calendar.events = [event(w, "r", repeating: true)]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        let id = w.item("Event r").task.id
        try w.model.move(id, to: dec(25))
        try w.model.drop(id)
        #expect(try w.store.rememberedEvents().isEmpty)
    }

    @Test func undoRemembersTheRepeatAgain() throws {
        let w = try world()
        calendar.events = [event(w, "r", repeating: true)]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        try w.model.drop(w.item("Event r").task.id)
        try w.model.undoDrop()
        #expect(w.model.today.count == 1)
        #expect(try w.store.rememberedEvents() == ["r"])
    }

    @Test func endedEventsDisappear() throws {
        let w = try world()
        calendar.events = [event(w, "a")]
        w.set(dec(24), 11, 59)
        try w.model.refresh()
        #expect(w.model.events.count == 1)
        w.set(dec(24), 12, 0)
        try w.model.refresh()
        #expect(w.model.events.isEmpty)
        #expect(w.model.mugLevel == 1)
    }

    @Test func noPermissionStillWorks() throws {
        let w = try world()
        calendar.events = [event(w, "a")]
        calendar.allowed = false
        try w.add("task")
        try w.model.toggle(w.item("task"))
        #expect(w.model.events.isEmpty)
        #expect(w.model.mugLevel == 0)
    }

    @Test func deletedEventKeepsItsTask() throws {
        let w = try world()
        calendar.events = [event(w, "a")]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        calendar.events = []
        try w.model.refresh()
        #expect(w.model.today.map(\.task.title) == ["Event a"])
    }

    @Test func theClockWakesWhenAnEventEnds() throws {
        let w = try world()
        calendar.events = [event(w, "a", hour: 9), event(w, "late", hour: 23)]
        try w.model.refresh()
        #expect(w.model.wakeMinutes.contains(600))
        #expect(!w.model.wakeMinutes.contains(0))
    }

    @Test func aChangeInTheCalendarShowsAtOnce() throws {
        let w = try world()
        let clock = Clock(model: w.model, store: w.store)
        clock.start()
        calendar.events = [event(w, "new")]
        NotificationCenter.default.post(name: .EKEventStoreChanged, object: nil)
        #expect(w.model.events.map(\.id) == ["new"])
    }

    @Test func theRefusalGoesAwayOnceAccessIsGiven() async throws {
        let w = try world()
        calendar.allowed = false
        try await w.model.connectCalendar()
        #expect(w.model.calendarRefused)
        calendar.allowed = true
        try w.model.refresh()
        #expect(!w.model.calendarRefused)
    }

    @Test func aPersonalRepeatStaysPersonal() throws {
        let w = try world()
        calendar.events = [24, 25, 26].map { event(w, "r", dec($0), repeating: true) } + [event(w, "r2", dec(25), repeating: true)]
        try w.model.refresh()
        try w.model.accept(w.model.events[0])
        try w.model.setPersonal(w.item("Event r").task.id, true)
        w.set(dec(25), 9)
        try w.model.refresh()
        let next = try #require(w.model.today.first { $0.task.eventKey == "r@2026-12-25" })
        #expect(next.task.isPersonal)
        // Another event with a similar name is not.
        try w.model.accept(try #require(w.model.events.first { $0.id == "r2" }))
        #expect(!w.item("Event r2").task.isPersonal)
        // Switching it off lasts too.
        try w.model.setPersonal(next.task.id, false)
        w.set(dec(26), 9)
        try w.model.refresh()
        #expect(w.model.today.first { $0.task.eventKey == "r@2026-12-26" }?.task.isPersonal == false)
    }
}
