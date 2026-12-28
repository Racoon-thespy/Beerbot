import Testing
@testable import BeerbotCore

@Suite struct ReminderTests {
    private func at(_ minute: Int, day: Day = dec(25), waiting: Int = 1, fired: Set<ReminderSlot> = []) -> ReminderSlot? {
        reminder(day: day, minute: minute, decisionsWaiting: waiting, alreadyFired: fired)
    }

    @Test func eachSlotHasFiveMinutes() {
        #expect(at(659) == nil)
        #expect(at(660) == .morning)
        #expect(at(665) == .morning)
        #expect(at(666) == nil)
        #expect(at(840) == .afternoon)
        #expect(at(1020) == .spill)
        #expect(at(1025) == .spill)
        #expect(at(1026) == nil)
    }

    @Test func nothingWaitingMeansNoReminder() { #expect(at(660, waiting: 0) == nil) }

    @Test func noRemindersAtWeekends() {
        #expect(at(660, day: dec(26)) == nil)
        #expect(at(1020, day: dec(27)) == nil)
    }

    @Test func eachSlotFiresOnce() {
        #expect(at(660, fired: [.morning]) == nil)
        #expect(at(840, fired: [.morning]) == .afternoon)
    }
}
