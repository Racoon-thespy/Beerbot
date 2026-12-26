import BeerbotCore
import BeerbotStore
import Foundation
import Testing
@testable import Beerbot

func dec(_ day: Int) -> Day { Day(2026, 12, day) }
func isClose(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 0.0001 }

/// A model on a store in memory, with a clock the test sets.
@MainActor final class World {
    let store: Store
    private(set) var model: AppModel!
    var date = Date.distantPast
    var zone = TimeZone(identifier: "Asia/Kolkata")!

    private let calendar: (any CalendarSource)?

    init(_ day: Day = dec(24), _ hour: Int = 10, _ minute: Int = 0, calendar: (any CalendarSource)? = nil) throws {
        self.calendar = calendar
        store = try Store(path: ":memory:")
        set(day, hour, minute)
        try restart()
    }

    func set(_ day: Day, _ hour: Int, _ minute: Int = 0) { date = moment(day, hour, minute) }

    func moment(_ day: Day, _ hour: Int, _ minute: Int = 0) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        return calendar.date(from: DateComponents(year: day.year, month: day.month, day: day.day, hour: hour, minute: minute))!
    }

    func restart() throws { model = try AppModel(store: store, now: { self.date }, timeZone: { self.zone }, calendar: calendar) }

    func add(_ title: String, day: Day? = nil, repeats: Repeat = .none) throws {
        try model.add(QuickAdd(title: title, day: day, repeats: repeats))
        date += 1
    }

    func item(_ title: String) -> ListedTask {
        (model.today + model.week + model.month).first { $0.task.title == title }!
    }
}

@MainActor @Suite struct AppModelTests {
    @Test func aTickIsDrunkFromTheMugIntoTheBarrel() throws {
        let w = try World()
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        #expect(isClose(w.model.mugLevel, 0.5))
        #expect(isClose(w.model.barrelLevel, 0.5))
        #expect(w.model.drinks == 1)
        #expect(w.item("a").isDone)
    }

    @Test func everythingIsStillThereAfterARestart() throws {
        let w = try World()
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        try w.restart()
        #expect(isClose(w.model.mugLevel, 0.5))
        #expect(w.model.today.map(\.task.title) == ["b", "a"])
    }

    @Test func everyTickIsADrinkAndUntickingIsNot() throws {
        let w = try World()
        for title in ["a", "b", "c"] { try w.add(title) }
        try w.model.toggle(w.item("a"))
        try w.model.toggle(w.item("b"))
        #expect(w.model.drinks == 2)
        try w.model.toggle(w.item("b"))
        #expect(w.model.drinks == 2)
    }

    @Test func lastTickIsProudEvenAfterASpill() throws {
        let w = try World(dec(25))
        try w.add("old", day: dec(21)); try w.add("new")
        try w.model.spillIgnored()
        try w.model.toggle(w.item("old"))
        #expect(w.model.mood != .proudOfYou)
        try w.model.toggle(w.item("new"))
        #expect(w.model.mood == .proudOfYou)
        #expect(w.model.mugLevel == 0)
    }

    @Test func untickRestoresBoth() throws {
        let w = try World()
        for title in ["a", "b", "c"] { try w.add(title) }
        try w.model.toggle(w.item("a"))
        let (mug, barrel) = (w.model.mugLevel, w.model.barrelLevel)
        try w.model.toggle(w.item("b"))
        try w.model.toggle(w.item("b"))
        #expect(isClose(w.model.mugLevel, mug) && isClose(w.model.barrelLevel, barrel))
        #expect(!w.item("b").isDone)
    }

    @Test func spillHitsMugOnly() throws {
        let w = try World(dec(25))
        try w.add("old", day: dec(21)); try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a")); try w.model.toggle(w.item("b"))
        let (mug, barrel) = (w.model.mugLevel, w.model.barrelLevel)
        try w.model.spillIgnored()
        try w.model.spillIgnored()
        #expect(isClose(w.model.mugLevel, mug * 0.85))
        #expect(isClose(w.model.barrelLevel, barrel))
        #expect(w.model.mood == .imFine)
        try w.restart()
        #expect(w.model.mood == .imFine)
        try w.model.toggle(w.item("old"))
        #expect(w.model.mood != .imFine)
    }

    @Test func nothingIgnoredNothingSpilled() throws {
        let w = try World(dec(25))
        try w.add("a")
        try w.model.spillIgnored()
        #expect(w.model.mood == .slowSip)
    }

    @Test func overnightSleep() throws {
        let w = try World(dec(24), 16)
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        let barrel = w.model.barrelLevel
        w.set(dec(25), 9)
        try w.model.refresh()
        #expect(w.model.mugLevel == 1)
        #expect(isClose(w.model.barrelLevel, barrel))
        #expect(w.model.today.map(\.task.title) == ["b"])
        #expect(w.model.mood == .slowSip)
    }

    @Test func travelWestDoesNotRefill() throws {
        let w = try World(dec(25), 1)
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        w.zone = TimeZone(identifier: "America/New_York")!
        try w.model.refresh()
        #expect(w.model.mugLevel == 1)
        w.zone = TimeZone(identifier: "Asia/Kolkata")!
        try w.model.refresh()
        #expect(isClose(w.model.mugLevel, 0.5))
    }

    @Test func dropThenUndo() throws {
        let w = try World(dec(25))
        try w.add("old", day: dec(21)); try w.add("a")
        try w.model.toggle(w.item("a"))
        let before = (w.model.today, w.model.mugLevel, w.model.barrelLevel)
        try w.model.drop(w.item("old").task.id)
        #expect(w.model.mugLevel == 0)
        #expect(w.model.today.count == 1)
        try w.model.undoDrop()
        #expect(w.model.today == before.0)
        #expect(isClose(w.model.mugLevel, before.1) && isClose(w.model.barrelLevel, before.2))
        try w.restart()
        #expect(w.model.today == before.0)
    }

    @Test func undoAfterAnotherTickKeepsThatTick() throws {
        let w = try World()
        for title in ["a", "b", "c"] { try w.add(title) }
        try w.model.drop(w.item("a").task.id)
        try w.model.toggle(w.item("b"))
        try w.model.undoDrop()
        #expect(isClose(w.model.mugLevel, 0.5))
        #expect(w.model.today.count == 3)
    }

    @Test func moveAndDoTodaySettleADecision() throws {
        let w = try World(dec(25))
        try w.add("a", day: dec(21)); try w.add("b", day: dec(21))
        #expect(w.model.decisionsWaiting == 2)
        #expect(w.model.mood == .deadInside)
        try w.model.doToday(w.item("a").task.id)
        try w.model.move(w.item("b").task.id, to: dec(28))
        #expect(w.model.decisionsWaiting == 0)
        #expect(w.model.today.map(\.task.title) == ["a"])
        w.set(dec(28), 10)
        try w.model.refresh()
        try w.model.toggle(w.item("a"))
        #expect(isClose(w.model.mugLevel, 0.5))
        try w.model.toggle(w.item("b"))
        #expect(w.model.mugLevel == 0)
        #expect(isClose(w.model.barrelLevel, 0.875))
    }

    @Test func movedRepeatPaysOnce() throws {
        let w = try World(dec(21))
        try w.add("gym", repeats: .daily)
        try w.model.move(w.item("gym").task.id, to: dec(24))
        w.set(dec(24), 10)
        try w.model.refresh()
        try w.model.toggle(w.item("gym"))
        #expect(isClose(try w.store.mug(on: dec(24)).level, 0.75))
        try w.model.toggle(w.item("gym"))
        #expect(w.item("gym").task.moveCount == 1)
        try w.model.toggle(w.item("gym"))
        w.set(dec(25), 10)
        try w.model.refresh()
        try w.model.toggle(w.item("gym"))
        #expect(isClose(try w.store.mug(on: dec(25)).level, 1))
    }

    @Test func earlyMonthlyTickPoursIntoBarrel() throws {
        let w = try World(dec(10))
        try w.add("rent", repeats: .monthly(day: 31)); try w.add("a")
        try w.model.toggle(w.item("rent"))
        #expect(w.model.mugLevel == 1)
        #expect(isClose(w.model.barrelLevel, 0.5))
        #expect(w.model.drinks == 1)
    }

    @Test func blankTaskIsNotAdded() throws {
        let w = try World()
        try w.add("  ")
        #expect(w.model.today.isEmpty)
    }

    @Test func tickJustAfterMidnightLandsOnTheNewDay() throws {
        let w = try World(dec(24), 23, 59)
        try w.add("a"); try w.add("b")
        let stale = w.item("a")
        w.set(dec(25), 0, 1)
        try w.model.toggle(stale)
        #expect(isClose(w.model.mugLevel, 0.5))
        #expect(try w.store.mug(on: dec(24)).level == 0)
    }

    @Test func doTodayLeavesADoneTaskDone() throws {
        let w = try World(dec(24))
        try w.add("early", day: dec(27))
        try w.model.toggle(w.item("early"))
        try w.model.doToday(w.item("early").task.id)
        #expect(w.item("early").isDone)
    }
}
