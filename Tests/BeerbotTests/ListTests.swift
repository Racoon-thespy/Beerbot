import BeerbotCore
import Foundation
import Testing
@testable import Beerbot

@MainActor @Suite struct ListTests {
    private func state(_ w: World) -> ListState { ListState(app: w.model) }

    @Test func weekGroupsDailyCopiesIntoOneRow() throws {
        let w = try World(dec(23))
        try w.add("gym", repeats: .daily); try w.add("report")
        try w.model.toggle(w.item("gym"))
        let s = state(w)
        s.tab = .week
        #expect(s.rows.count == 2)
        let gym = s.rows.first { $0.item.task.title == "gym" }!
        #expect(gym.item.key.period == dec(23))
        #expect(gym.done == 1 && gym.total == 5)
        #expect(gym.canTick)
        #expect(s.doneCount == 1 && s.totalCount == 6)
    }

    @Test func weekdayTaskCannotBeTickedOnSaturday() throws {
        let w = try World(dec(24))
        try w.add("standup", repeats: .weekdays)
        w.set(dec(26), 10)
        try w.model.refresh()
        let s = state(w)
        s.tab = .week
        #expect(s.rows.map(\.canTick) == [false])
        s.toggle(s.rows[0])
        #expect(w.model.barrelLevel == 0)
    }

    @Test func todayCountsLikeTheMug() throws {
        let w = try World()
        for title in ["a", "b", "c"] { try w.add(title) }
        let s = state(w)
        s.toggle(s.rows[0])
        #expect(s.doneCount == 1 && s.totalCount == 3)
        #expect(isClose(s.level, 2.0 / 3))
    }

    @Test func arrowsMoveTheSelectionAndStopAtTheEnds() throws {
        let w = try World()
        for title in ["a", "b"] { try w.add(title) }
        let s = state(w)
        s.selectNext(1)
        #expect(s.selected?.item.task.title == "a")
        s.selectNext(1); s.selectNext(1)
        #expect(s.selected?.item.task.title == "b")
        s.selectNext(-1); s.selectNext(-1)
        #expect(s.selected?.item.task.title == "a")
    }

    @Test func selectionFollowsTheTaskWhenItSinks() throws {
        let w = try World()
        for title in ["a", "b"] { try w.add(title) }
        let s = state(w)
        s.selectNext(1)
        s.toggle(s.selected!)
        #expect(s.rows.map(\.item.task.title) == ["b", "a"])
        #expect(s.selected?.item.task.title == "a")
    }

    @Test func dropOffersUndoForTenSeconds() throws {
        let w = try World()
        try w.add("a")
        let s = state(w)
        s.drop(s.rows[0])
        #expect(s.rows.isEmpty && s.canUndo)
        s.undo()
        #expect(s.rows.count == 1 && !s.canUndo)
        s.drop(s.rows[0])
        s.undoExpired()
        #expect(!s.canUndo)
    }

    @Test func changesAreReported() throws {
        let w = try World()
        try w.add("a")
        let s = state(w)
        var count = 0
        s.onChange = { count += 1 }
        s.doToday(s.rows[0])
        s.move(s.rows[0], to: dec(28))
        #expect(count == 2)
        #expect(s.rows.isEmpty)
    }

    @Test func detailsUnderATitle() throws {
        let w = try World(dec(25))
        try w.add("old", day: dec(22))
        try w.model.move(w.item("old").task.id, to: dec(23))
        let s = state(w)
        #expect(ListText.details(s.rows[0].item, on: dec(25)) == [Copy.age(2), Copy.moved(1)])
        try w.add("new")
        #expect(ListText.details(w.item("new"), on: dec(25)).isEmpty)
    }

    @Test func personalIsSwitchedOnAndOffWithoutTouchingTheRest() throws {
        let w = try World()
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        let s = state(w)
        let before = (w.item("a"), w.model.mugLevel, w.model.drinks)
        let row = s.rows.first { $0.item.isDone }!
        s.setPersonal(row, true)
        #expect(w.item("a").task.isPersonal && !w.item("b").task.isPersonal)
        #expect(ListText.details(w.item("a"), on: dec(24)) == [Copy.personal])
        try w.model.setPersonal(row.id, false)
        #expect(w.item("a") == before.0 && w.model.mugLevel == before.1 && w.model.drinks == before.2)
    }
}
