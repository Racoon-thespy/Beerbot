import Foundation
import Testing
@testable import BeerbotCore

@Suite struct MoodTests {
    private func mood(_ tasks: [TaskItem], done: [Completion] = [], on day: Day = dec(25), minute: Int = 600, spilled: Bool = false) -> Mood {
        restingMood(MoodInput(today: Planner.today(tasks, done, on: day), day: day, minute: minute, spilledSinceLastTick: spilled))
    }

    @Test func emptyListIsNormal() { #expect(mood([]) == .slowSip) }

    @Test func freshTaskIsNormal() { #expect(mood([make(startsOn: dec(25))]) == .slowSip) }

    @Test func spillBeatsEverything() {
        #expect(mood([make(startsOn: dec(21))], spilled: true) == .imFine)
        #expect(mood([], spilled: true) == .imFine)
    }

    @Test func waitingDecision() { #expect(mood([make(startsOn: dec(21))]) == .deadInside) }

    @Test func timedTaskPastItsTime() {
        var task = make(startsOn: dec(25))
        task.dueMinute = 600
        #expect(mood([task], minute: 599) == .slowSip)
        #expect(mood([task], minute: 600) == .deadInside)
        #expect(mood([task], done: [ticked(task, on: dec(25))], minute: 700) == .proudOfYou)
    }

    @Test func everythingDone() {
        let a = make(startsOn: dec(25)), b = make(startsOn: dec(25))
        #expect(mood([a, b], done: [ticked(a, on: dec(25))]) == .slowSip)
        #expect(mood([a, b], done: [ticked(a, on: dec(25)), ticked(b, on: dec(25))]) == .proudOfYou)
    }

    @Test func goingFlatAfterTwoWorkdays() {
        #expect(mood([make(startsOn: dec(24))]) == .slowSip)
        #expect(mood([make(startsOn: dec(23))]) == .sureYouWill)
    }
}
