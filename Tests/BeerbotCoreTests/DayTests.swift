import Foundation
import Testing
@testable import BeerbotCore

@Suite struct DayTests {
    @Test func fridayToWednesdayIsThreeWorkdays() {
        #expect(Day(2026, 12, 25).workdays(until: Day(2026, 12, 30)) == 3)
        #expect(Day(2026, 12, 25).workdays(until: Day(2026, 12, 27)) == 0)
    }

    @Test func workdaysNeverGoBackwards() {
        #expect(Day(2026, 12, 25).workdays(until: Day(2026, 12, 21)) == 0)
    }

    @Test func weekStartsOnMonday() {
        #expect(Day(2026, 12, 27).weekStart == Day(2026, 12, 21))
        #expect(Day(2026, 12, 28).weekStart == Day(2026, 12, 28))
    }

    @Test func sameMomentDiffersByTimeZone() {
        let date = Date(timeIntervalSince1970: 1_798_225_200) // 2026-12-25 19:00 UTC
        #expect(Day(date, in: TimeZone(identifier: "Asia/Kolkata")!) == Day(2026, 12, 26))
        #expect(Day(date, in: TimeZone(identifier: "UTC")!) == Day(2026, 12, 25))
    }

    @Test func shortMonthEnds() {
        #expect(Day(2027, 2, 3).lastOfMonth == Day(2027, 2, 28))
        #expect(Day(2026, 12, 25).lastOfMonth == Day(2026, 12, 31))
    }

    @Test func addingCrossesYears() {
        #expect(Day(2026, 12, 31).adding(days: 1) == Day(2027, 1, 1))
        #expect(Day(2027, 1, 1).adding(days: -1) == Day(2026, 12, 31))
    }

    @Test func isoTextSurvivesRoundTrip() {
        #expect(Day(2027, 1, 5).iso == "2027-01-05")
        #expect(Day(iso: "2027-01-05") == Day(2027, 1, 5))
        #expect(Day(iso: "2027-02-30") == nil)
        #expect(Day(iso: "soon") == nil)
    }

    @Test func onlyMondayToFridayAreWorkdays() {
        let week = (21...27).map { Day(2026, 12, $0) }
        #expect(week.map(\.weekday) == [1, 2, 3, 4, 5, 6, 7])
        #expect(week.map(\.isWorkday) == [true, true, true, true, true, false, false])
    }
}
