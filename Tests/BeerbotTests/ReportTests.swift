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

    // MARK: Copy for work

    private let british = Locale(identifier: "en_GB")

    private func copy(_ w: World, _ lastDay: Day) throws -> String {
        workCopy(try #require(try w.model.report(endingOn: lastDay)), personal: try w.model.personalTasks(), locale: british)
    }

    @Test func theWorkCopyIsPlainAndHasNothingPersonal() throws {
        let w = try World(jan(4))
        try w.add("Homepage review", repeats: .daily)
        for title in ["Expense report", "Release sign-off", "dentist", "gym"] { try w.add(title) }
        for title in ["Homepage review", "gym"] { try w.model.toggle(w.item(title)) }
        try refresh(w, jan(5))
        for title in ["Release sign-off", "Homepage review"] { try w.model.toggle(w.item(title)) }
        try w.model.drop(w.item("Expense report").task.id)
        try w.model.undoDrop()
        for title in ["dentist"] { try w.model.setPersonal(w.item(title).task.id, true) }
        // Marked only after it was finished.
        let gym = try #require(try w.store.tasks().first { $0.title == "gym" })
        try w.model.setPersonal(gym.id, true)
        #expect(try copy(w, jan(7)) == """
            Week of 1–7 Jan

            Mon 4 Jan
            • Homepage review

            Tue 5 Jan
            • Release sign-off
            • Homepage review

            Still open
            • Expense report
            """)
    }

    @Test func emptyPartsOfTheWorkCopyAreLeftOut() throws {
        let w = try World(dec(31))
        try w.add("gym"); try w.add("report")
        try w.model.toggle(w.item("report"))
        w.set(jan(1), 10)
        try w.model.toggle(w.item("gym"))
        #expect(try copy(w, dec(31)) == "Week of 25–31 Dec\n\nThu 31 Dec\n• report\n\nStill open\n• gym")
        // Its week was already saved.
        try w.model.setPersonal(w.item("gym").task.id, true)
        #expect(try copy(w, dec(31)) == "Week of 25–31 Dec\n\nThu 31 Dec\n• report")
        #expect(try copy(w, jan(7)) == "Week of 1–7 Jan")
    }

    @Test func aWeekAcrossTwoMonthsNamesBoth() throws {
        let w = try World(Day(2026, 11, 28))
        #expect(try copy(w, dec(3)) == "Week of 27 Nov – 3 Dec")
    }
}
