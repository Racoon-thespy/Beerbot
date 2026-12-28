import BeerbotCore
import Testing
@testable import Beerbot

@Suite struct VoiceTests {
    @Test func everyLineComesUpBeforeOneRepeats() {
        var voice = Voice()
        let lines = Moment.dayDone.lines
        for _ in 0..<5 {
            #expect(Set(lines.map { _ in voice.line(for: .dayDone) }) == Set(lines))
        }
    }

    @Test func neverTheSameLineTwiceInARow() {
        var voice = Voice()
        var last = ""
        for _ in 0..<50 {
            let line = voice.line(for: .spilled)
            #expect(line != last)
            last = line
        }
    }

    @Test func threeDaysIsOnlySaidOnTheThirdDay() {
        #expect(Moment.waiting(days: 3).lines.contains("Three days. Sure, tomorrow then."))
        #expect(!Moment.waiting(days: 4).lines.contains("Three days. Sure, tomorrow then."))
        #expect(!Moment.waiting(days: 4).lines.isEmpty)
    }

    @Test func oneDownIsOnlySaidForTheFirst() {
        #expect(Moment.ticked(isFirst: true).lines.contains("One down. Don’t get cocky."))
        #expect(!Moment.ticked(isFirst: false).lines.contains("One down. Don’t get cocky."))
    }
}

/// What he says as the day goes on.
@MainActor @Suite struct SpeechTests {
    @Test func aNudgeNamesTheTaskUntilItIsDone() throws {
        let w = try World(dec(25), 9)
        try w.add("call the bank"); try w.add("b")
        w.model.speak(about: ["call the bank"])
        #expect(try #require(w.model.line).contains("call the bank"))
        w.model.speak(about: ["call the bank", "b"])
        #expect(try #require(w.model.line).contains("2"))
        try w.model.drop(w.item("call the bank").task.id)
        #expect(w.model.line == nil)
    }

    @Test func longNamesAreCutToFitTheBubble() {
        let long = String(repeating: "word ", count: 30)
        #expect(Moment.nudge([long]).lines.allSatisfy { $0.count < 90 && $0.contains("\u{2026}") })
    }

    @Test func silentUntilSomethingHappens() throws {
        let w = try World(dec(25), 9)
        try w.add("a")
        w.model.speak()
        #expect(w.model.line == nil)
    }

    @Test func ticksGetAnAnswerAndTheLastOneEndsTheDay() throws {
        let w = try World(dec(25), 9)
        try w.add("a"); try w.add("b"); try w.add("c")
        try w.model.toggle(w.item("a"))
        #expect(w.model.moment == .ticked(isFirst: true))
        try w.model.toggle(w.item("b"))
        #expect(w.model.moment == .ticked(isFirst: false))
        try w.model.toggle(w.item("c"))
        #expect(w.model.moment == .dayDone)
        #expect(Moment.dayDone.lines.contains(try #require(w.model.line)))
    }

    @Test func untickingTakesThePraiseBack() throws {
        let w = try World(dec(25), 9)
        try w.add("a"); try w.add("b")
        try w.model.toggle(w.item("a"))
        try w.model.toggle(w.item("a"))
        #expect(w.model.line == nil)
    }

    @Test func oldTaskIsMockedUntilItIsDecided() throws {
        let w = try World(dec(25), 9)
        try w.add("old", day: dec(22)); try w.add("a")
        w.model.speak()
        #expect(w.model.moment == .waiting(days: 3))
        try w.model.drop(w.item("old").task.id)
        #expect(w.model.line == nil)
    }

    @Test func missedDailyTaskCountsItsMisses() throws {
        let w = try World(dec(25), 9)
        try w.model.add(QuickAdd(title: "gym", day: dec(21), repeats: .daily))
        w.model.speak()
        #expect(w.model.moment == .waiting(days: 4))
    }

    @Test func spillReplacesTheNagging() throws {
        let w = try World(dec(25), 9)
        try w.add("old", day: dec(21))
        w.model.speak()
        try w.model.spillIgnored()
        #expect(w.model.moment == .spilled)
    }

    @Test func reminderAsksForTheDecisionEvenAfterYesterdaysSpill() throws {
        let w = try World(dec(24), 17)
        try w.add("old", day: dec(18))
        try w.model.spillIgnored()
        w.set(dec(25), 11, 0)
        try w.model.refresh()
        w.model.speak(at: .morning)
        #expect(w.model.moment == .waiting(days: 5))
        try w.model.refresh()
        #expect(w.model.moment == .waiting(days: 5))
        w.model.speak(at: .spill)
        #expect(w.model.moment == .spilled)
    }

    @Test func newTaskEndsTheDayDoneLine() throws {
        let w = try World(dec(25), 9)
        try w.add("a")
        try w.model.toggle(w.item("a"))
        try w.add("b")
        #expect(w.model.line == nil)
    }
}
