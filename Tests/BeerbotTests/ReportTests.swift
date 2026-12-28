import BeerbotCore
import BeerbotStore
import Foundation
import Testing
@testable import Beerbot

private func jan(_ day: Int) -> Day { Day(2027, 1, day) }

/// Weeks end on Thursday 24 and 31 December 2026.
@MainActor @Suite struct ReportTests {
    private func refresh(_ w: World, _ day: Day, _ hour: Int = 10) throws {
        w.set(day, hour)
        try w.model.refresh()
    }

    @Test func aLateTickOnThursdayIsInTheSavedReport() throws {
        let w = try World(dec(28))
        try w.add("a"); try w.add("b")
        w.set(dec(31), 23)
        try w.model.toggle(w.item("a"))
        #expect(try w.store.reportDays().isEmpty)
        #expect(try w.model.report(endingOn: dec(31))?.finished.map(\.title) == ["a"])
        try refresh(w, jan(1), 0)
        let saved = try #require(try w.store.report(lastDay: dec(31)))
        #expect(saved.finished.map(\.title) == ["a"] && saved.open.map(\.title) == ["b"])
        #expect(try w.model.report(endingOn: dec(31)) == saved)
        #expect(w.model.reportDays == [dec(31), jan(7)])
    }

    @Test func aSavedReportNeverChanges() throws {
        let w = try World(dec(28))
        for title in ["done", "moved", "dropped"] { try w.add(title) }
        try w.model.toggle(w.item("done"))
        try refresh(w, jan(1))
        let saved = try w.model.report(endingOn: dec(31))
        #expect(saved?.total == 3)
        w.set(jan(2), 10)
        try w.model.move(w.item("moved").task.id, to: jan(20))
        try w.model.drop(w.item("dropped").task.id)
        try w.model.toggle(w.item("done"))
        try w.restart()
        #expect(try w.model.report(endingOn: dec(31)) == saved)
        #expect(try w.model.report(endingOn: jan(7))?.dropped == 1)
    }

    @Test func weeksWithoutBeerbotAreSavedLaterAndEmptyOnesAreNot() throws {
        let w = try World(dec(8))
        try w.add("a")
        try w.model.toggle(w.item("a"))
        try w.add("b", day: dec(22))
        try refresh(w, dec(25))
        // 10 December has a tick, 17 December nothing, 24 December an open task.
        #expect(try w.store.reportDays() == [dec(10), dec(24)])
        #expect(try w.store.report(lastDay: dec(24))?.open.map(\.title) == ["b"])
    }

    @Test func aNewListHasOnlyTheCurrentWeek() throws {
        let w = try World(dec(28))
        #expect(w.model.reportDays == [dec(31)])
        #expect(try w.model.report(endingOn: dec(31))?.isEmpty == true)
        #expect(try w.model.report(endingOn: dec(24)) == nil)
    }

    /// Friday in India is still Thursday in America.
    @Test func flyingWestOpensTheWeekAgain() throws {
        let w = try World(dec(28))
        try w.add("a")
        try refresh(w, jan(1), 8)
        #expect(try w.store.report(lastDay: dec(31))?.finished.isEmpty == true)
        w.zone = TimeZone(identifier: "America/Los_Angeles")!
        try w.model.refresh()
        #expect(w.model.day == dec(31) && w.model.reportDays == [dec(31)])
        try w.model.toggle(w.item("a"))
        try refresh(w, jan(1))
        #expect(try w.model.report(endingOn: dec(31))?.finished.map(\.title) == ["a"])
    }

    @Test func spilledBeerIsInTheReport() throws {
        let w = try World(dec(21))
        try w.add("a")
        w.set(dec(25), 17)
        try w.model.spillIgnored()
        #expect(try w.model.report(endingOn: dec(31))?.spills == 1)
    }
}
