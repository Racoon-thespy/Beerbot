import Testing
@testable import BeerbotCore

@Suite struct ReportTimeTests {
    private func due(_ day: Day, _ hour: Int, _ minute: Int = 0, shown: Day? = nil) -> Day? {
        reportDue(day: day, minute: hour * 60 + minute, lastShown: shown)
    }

    @Test func itComesOnThursdayAtNine() {
        #expect(due(dec(31), 20, 59) == nil)
        #expect(due(dec(31), 21) == dec(31))
        #expect(due(dec(31), 21, 59) == dec(31))
        #expect(due(dec(31), 22) == nil)
    }

    @Test func aMissedOneComesLaterButNotAtNight() {
        let friday = Day(2027, 1, 1), saturday = Day(2027, 1, 2), wednesday = Day(2027, 1, 6)
        #expect(due(friday, 8, 59) == nil)
        #expect(due(friday, 9) == dec(31))
        #expect(due(saturday, 10) == dec(31))
        #expect(due(wednesday, 21, 59) == dec(31))
        #expect(due(wednesday, 22) == nil)
        // Too late now: the next one is hours away.
        #expect(due(Day(2027, 1, 7), 10) == nil)
    }

    @Test func eachReportComesOnce() {
        #expect(due(dec(31), 21, 5, shown: dec(31)) == nil)
        #expect(due(Day(2027, 1, 1), 9, shown: dec(31)) == nil)
        #expect(due(dec(31), 21, shown: dec(24)) == dec(31))
    }
}
