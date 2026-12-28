import AppKit
@testable import BeerbotCore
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

    @Test func movingADailyTaskDoesNotHideItsMisses() throws {
        let w = try World(dec(21))
        try w.add("gym", repeats: .daily)
        try refresh(w, dec(26))
        try w.model.toggle(w.item("gym"))
        try refresh(w, dec(29))
        // Friday, Sunday, Monday, and today's.
        #expect(try w.model.report(endingOn: dec(31))?.openCount == 4)
        try w.model.move(w.item("gym").task.id, to: dec(31))
        #expect(try w.model.report(endingOn: dec(31))?.openCount == 3)
        #expect(try w.model.report(endingOn: dec(31))?.open.map(\.title) == ["gym"])
        try w.restart()
        try refresh(w, dec(31))
        try w.model.move(w.item("gym").task.id, to: jan(5))
        #expect(try w.model.report(endingOn: dec(31))?.openCount == 3)
        try refresh(w, jan(1))
        #expect(try w.model.report(endingOn: dec(31))?.openCount == 3)
        // The next week starts clean.
        #expect(try w.model.report(endingOn: jan(7))?.openCount == 0)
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

    // MARK: The page

    /// Two saved weeks and the current one.
    private func threeWeeks() throws -> (World, ListState) {
        let w = try World(dec(15))
        for (day, title) in [(dec(15), "a"), (dec(22), "b"), (dec(28), "c")] {
            try refresh(w, day)
            try w.add(title)
            try w.model.toggle(w.item(title))
        }
        return (w, ListState(app: w.model))
    }

    @Test func theArrowsGoThroughTheWeeksAndStopAtBothEnds() throws {
        let (w, s) = try threeWeeks()
        #expect(s.report == nil && s.reportDay == nil)
        s.openReport(nil)
        #expect(s.reportDay == dec(31) && s.report?.finished.map(\.title) == ["c"])
        s.stepReport(1)
        #expect(s.reportDay == dec(31) && !s.canStepReport(1) && s.canStepReport(-1))
        s.stepReport(-1)
        #expect(s.reportDay == dec(24) && s.report?.finished.map(\.title) == ["b"])
        s.stepReport(-1); s.stepReport(-1)
        #expect(s.reportDay == dec(17) && !s.canStepReport(-1))
        s.closeReport()
        #expect(s.report == nil && s.reportDay == nil)
        // A week that is not there, such as a report announced long ago.
        s.openReport(dec(3))
        #expect(s.reportDay == dec(31))
        _ = w
    }

    @Test func theListAlwaysOpensOnToday() throws {
        let (w, _) = try threeWeeks()
        let list = ListPanel(app: w.model)
        let him = NSRect(x: 600, y: 600, width: 340, height: 170)
        list.toggle(under: him, report: dec(24))
        #expect(list.state.reportDay == dec(24))
        // Its way back says Week.
        list.state.closeReport()
        #expect(list.state.tab == .week)
        // He brings one while the list is open: a click turns the page instead of closing it.
        list.toggle(under: him, report: dec(31))
        #expect(list.isOpen && list.state.reportDay == dec(31))
        list.toggle(under: him)
        #expect(!list.isOpen)
        list.toggle(under: him)
        #expect(list.state.reportDay == nil && list.state.tab == .today)
        list.close()
        list.window?.orderOut(nil)
    }

    @Test func hisVerdictFitsTheWeek() {
        #expect(Moment.report(finished: 4, total: 4).lines == Copy.reportEverything)
        #expect(Moment.report(finished: 7, total: 10).lines == Copy.reportMost)
        #expect(Moment.report(finished: 69, total: 100).lines == Copy.reportSome)
        #expect(Moment.report(finished: 0, total: 3).lines == Copy.reportNothing)
        #expect(Moment.report(finished: 0, total: 0).lines == Copy.emptyList)
    }

    @Test func theVerdictStaysWhileTheWeekIsShown() throws {
        let (_, s) = try threeWeeks()
        s.openReport(nil)
        #expect(Copy.reportEverything.contains(s.verdict))
    }

    @Test func copyPutsExactlyTheWorkCopyOnThePasteboard() throws {
        let (w, s) = try threeWeeks()
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        s.openReport(nil)
        #expect(!s.hasCopied)
        s.copyReport(to: board)
        #expect(board.string(forType: .string) == workCopy(try #require(s.report), personal: []))
        #expect(s.hasCopied)
        s.stepReport(-1)
        #expect(!s.hasCopied)
        // Marked while the page is open.
        try w.store.save({ var t = $0; t.isPersonal = true; return t }(try #require(try w.store.tasks().first { $0.title == "b" })))
        s.copyReport(to: board)
        #expect(board.string(forType: .string)?.contains("• b") == false)
    }

    @Test func rowsWithNothingToSayAreLeftOut() {
        let id = UUID()
        func report(_ change: (inout WeekReport) -> Void) -> [String] {
            var r = weekReport(lastDay: dec(31), asOf: dec(31), tasks: [], done: [], spills: 0) { _ in nil }
            change(&r)
            return ReportText.rows(r, british).map { "\($0.name): \($0.value)" }
        }
        #expect(report { _ in }.isEmpty)
        #expect(report {
            $0.finished = [.init(taskID: id, title: "a", day: dec(28), moves: 0)]
            ($0.openCount, $0.dropped, $0.spills) = (4, 2, 1)
        } == ["Best day: Mon 28 Dec · 1", "Still open: 4", "Dropped: 2", "Beer spilled: 1 time"])
        #expect(report { $0.spills = 3 } == ["Beer spilled: 3 times"])
    }
}
