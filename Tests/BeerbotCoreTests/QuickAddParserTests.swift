import Testing
@testable import BeerbotCore

@Suite struct QuickAddParserTests {
    /// Friday 25 December 2026, 10:00
    private func parse(_ text: String, ignoringDate: Bool = false) -> QuickAdd {
        parseQuickAdd(text, today: dec(25), minute: 600, ignoringDate: ignoringDate)
    }

    struct Case: Sendable, CustomTestStringConvertible {
        var text: String, title: String, day: Day?, minute: Int?, repeats: Repeat
        var testDescription: String { text }
        init(_ text: String, _ title: String, _ day: Day? = nil, _ minute: Int? = nil, _ repeats: Repeat = .none) {
            (self.text, self.title, self.day, self.minute, self.repeats) = (text, title, day, minute, repeats)
        }
    }

    @Test(arguments: [
        Case("send report fri 5pm", "send report", dec(25), 1020),
        Case("send report 5pm fri", "send report", dec(25), 1020),
        Case("send report fri 9am", "send report", Day(2027, 1, 1), 540),
        Case("send report on Friday at 5:30 pm", "send report", dec(25), 1050),
        Case("send report next fri", "send report", Day(2027, 1, 1)),
        Case("call bank tmr", "call bank", dec(26)),
        Case("call bank tomorrow 17:30", "call bank", dec(26), 1050),
        Case("call bank tod", "call bank", dec(25)),
        Case("call bank mon", "call bank", dec(28)),
        Case("lunch 12pm", "lunch", nil, 720),
        Case("call mum 9am", "call mum", dec(26), 540),
        Case("gym daily 7:30am", "gym", nil, 450, .daily),
        Case("gym every day", "gym", nil, nil, .daily),
        Case("gym every tue", "gym", nil, nil, .weekly),
        Case("standup weekdays", "standup", nil, nil, .weekdays),
        Case("pay rent monthly", "pay rent", nil, nil, .monthly(day: 31)),
        Case("pay rent 5 jan monthly", "pay rent", Day(2027, 1, 5), nil, .monthly(day: 5)),
        Case("pay rent every month 5 jan", "pay rent", Day(2027, 1, 5), nil, .monthly(day: 5)),
        Case("review budget weekly", "review budget", nil, nil, .weekly),
        Case("renew passport 24 jan", "renew passport", Day(2027, 1, 24)),
        Case("renew passport Jan 24th", "renew passport", Day(2027, 1, 24)),
        Case("renew passport 24 January 2028", "renew passport", Day(2028, 1, 24)),
        Case("party 31 dec 8pm", "party", dec(31), 1200),
    ])
    func understands(_ c: Case) {
        let r = parse(c.text)
        #expect(r.title == c.title)
        #expect(r.day == c.day)
        #expect(r.minute == c.minute)
        #expect(r.repeats == c.repeats)
        #expect(r.matchedText != nil)
    }

    @Test(arguments: [
        "buy sun cream", "write may report", "fri", "daily", "tomorrow 5pm", "buy 24 eggs", "read chapter 5",
        "call 5551234", "fix 31 feb bug", "meet at 25:00", "plan may", "24 jan", "watch 13pm",
    ])
    func leavesAlone(_ text: String) {
        #expect(parse(text) == QuickAdd(title: text))
    }

    @Test func matchedTextIsWhatTheChipStandsFor() {
        #expect(parse("send report fri 5pm").matchedText == "fri 5pm")
        #expect(parse("send report on fri at 5pm").matchedText == "on fri at 5pm")
    }

    @Test func removingTheChipKeepsTheWords() {
        #expect(parse("send report fri 5pm", ignoringDate: true) == QuickAdd(title: "send report fri 5pm"))
    }

    @Test func extraSpacesAreTrimmed() {
        #expect(parse("  send   report  fri ").title == "send report")
        #expect(parse("  send report ").title == "send report")
        #expect(parse("   ") == QuickAdd(title: ""))
    }

    @Test func theMeTagMakesATaskPersonal() {
        let gym = parse("gym weekly #me")
        #expect(gym.title == "gym" && gym.repeats == .weekly && gym.isPersonal)
        let call = parse("#ME call mum fri")
        #expect(call.title == "call mum" && call.day == dec(25) && call.isPersonal)
        let split = parse("call mum fri #me 5pm")
        #expect(split.title == "call mum" && split.minute == 1020 && split.matchedText == "fri 5pm")
        #expect(parse("gym fri #me", ignoringDate: true) == QuickAdd(title: "gym fri", isPersonal: true))
    }

    @Test func onlyTheWholeTagCounts() {
        #expect(parse("print #menu") == QuickAdd(title: "print #menu"))
        #expect(!parse("tell me").isPersonal)
        #expect(parse("#me").title == "")
    }
}
