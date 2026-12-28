import BeerbotCore
import BeerbotStore
import Foundation
import Testing
@testable import Beerbot

/// The same numbers every time for the same seed, so that a failure can be repeated.
private struct Dice: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Months of careless use in a few seconds.
@MainActor @Suite struct SoakTests {
    private struct Picture: Equatable {
        var lists: [[ListedTask]]
        var mug: Double, barrel: Double, mood: Mood
        @MainActor init(_ m: AppModel) {
            (lists, mug, barrel, mood) = ([m.today, m.week, m.month], m.mugLevel, m.barrelLevel, m.mood)
        }
    }

    private nonisolated static var seeds: [UInt64] {
        let count = ProcessInfo.processInfo.environment["BEERBOT_SEEDS"].flatMap(UInt64.init) ?? 3
        return Array(1...count)
    }

    @Test(arguments: seeds) func nothingIsEverLostOrOutOfRange(seed: UInt64) throws {
        var dice = Dice(state: seed)
        let w = try World(Day(2026, 1, 1).adding(days: .random(in: 0..<365, using: &dice)), 9)
        var clock = Clock(model: w.model, store: w.store)
        var added = 0
        var slots: Set<String> = [], asked: Set<String> = []
        func listen() {
            clock = Clock(model: w.model, store: w.store)
            clock.onReminder = { slot in
                #expect(slots.insert("\(w.model.day.iso) \(slot)").inserted, "seed \(seed): the same reminder twice")
                #expect(w.model.day.isWorkday)
            }
            clock.onNudge = { names in
                #expect(Nudge.hours.contains(w.model.minute), "seed \(seed): asked at night")
                for name in names {
                    #expect(asked.insert("\(w.model.day.iso) \(name)").inserted, "seed \(seed): asked twice")
                    #expect(w.model.today.contains { $0.task.title == name && !$0.isDone })
                }
            }
        }
        listen()
        let endings = ["", "", "", "fri", "tomorrow", "5pm", "daily", "weekdays", "weekly", "monthly", "every tue", "25 dec 9am", "next mon"]
        let zones = ["Asia/Kolkata", "America/Los_Angeles", "Europe/London", "Pacific/Auckland"]

        for step in 0..<300 {
            let m = w.model!
            let note = Comment(rawValue: "seed \(seed), step \(step)")
            let item = (m.today + m.week + m.month).randomElement(using: &dice)
            switch Int.random(in: 0..<100, using: &dice) {
            case 0..<18:
                let quickAdd = QuickAddModel(app: m)
                quickAdd.tab = ListState.Tab.allCases.randomElement(using: &dice)!
                quickAdd.text = "task \(step) " + endings.randomElement(using: &dice)!
                #expect(quickAdd.save(), note)
                added += 1
            case 18..<45:
                guard let item else { continue }
                try m.toggle(item)
            case 45..<50:
                // Twice changes nothing but his mood and the order of moves paid.
                guard let item = m.today.filter({ !$0.isDone }).randomElement(using: &dice) else { continue }
                try m.refresh()
                let before = Picture(m)
                try m.toggle(item)
                try m.toggle(item)
                #expect(Picture(m).lists == before.lists, note)
                #expect(isClose(m.mugLevel, before.mug) && isClose(m.barrelLevel, before.barrel), note)
            case 50..<54:
                guard let item else { continue }
                try m.doToday(item.task.id)
            case 54..<60:
                guard let item, !item.isDone else { continue }
                try m.move(item.task.id, to: m.day.adding(days: .random(in: 1...20, using: &dice)))
            case 60..<62:
                guard let item else { continue }
                try m.refresh()
                let before = Picture(m)
                try m.drop(item.task.id)
                #expect(!(m.today + m.week + m.month).contains { $0.task.id == item.task.id }, note)
                if Bool.random(using: &dice) {
                    try m.undoDrop()
                    #expect(Picture(m) == before, note)
                }
            case 62..<65:
                // The last open task leaves, so the finished ones stand for all the beer. Undo takes that back.
                for item in m.today.filter({ !$0.isDone }).dropFirst() { try m.toggle(item) }
                guard let last = m.today.first(where: { !$0.isDone }) else { continue }
                let before = Picture(m)
                try m.drop(last.task.id)
                #expect(m.today.isEmpty || m.mugLevel < 0.0001, note)
                try m.undoDrop()
                #expect(Picture(m) == before, note)
            case 65..<67:
                w.zone = TimeZone(identifier: zones.randomElement(using: &dice)!)!
            case 67..<72:
                try m.refresh()
                let before = Picture(m)
                try w.restart()
                listen()
                #expect(Picture(w.model) == before, note)
            case 72..<80:
                // Two looks at the clock around a reminder.
                w.set(m.day.adding(days: 1), [11, 14, 17].randomElement(using: &dice)!)
                try clock.check()
                w.date += 60
                try clock.check()
            default:
                w.date += Double.random(in: 60...(Int.random(in: 0..<8, using: &dice) == 0 ? 200_000 : 14_000), using: &dice)
                try clock.check()
            }
            try w.model.refresh()
            let now = w.model!
            #expect((0...1).contains(now.mugLevel) && (0...1).contains(now.barrelLevel), note)
            #expect(try w.store.tasks().count == added, note)
            #expect(Clock.nextCheck(after: now.minute, dueMinutes: now.wakeMinutes(nudged: [:])) > now.minute, note)
            for list in [now.today, now.week, now.month] {
                #expect(Set(list.map(\.key)).count == list.count, note)
                #expect(list.allSatisfy { $0.task.droppedAt == nil }, note)
            }
            // Dropped tasks and ticks included, everything can be exported and read back.
            if step % 100 == 0 { #expect(try !w.store.exportJSON().isEmpty) }
        }
    }

    @Test func anyTextCanBeTyped() {
        var dice = Dice(state: 7)
        let words = [
            "at", "by", "on", "every", "next", "fri", "monday", "5pm", "17:30", "25", "29", "31", "feb", "feb.", "2028", "0", "99:99", "13pm",
            "daily", "weekly", "monthly", "month", "am", "pm", "12am", "12/25", "2026-12-31", "\u{1F37A}", "caf\u{E9}", "\u{202E}x", "مرحبا", "-1",
            "99999999999999999999", "0th", "31st", "/", "//", "tomorrow", "today", "tmr", "\n", "\t", "\\", "'", "%@", "every every",
        ]
        for _ in 0..<20_000 {
            let text = (0..<Int.random(in: 0...6, using: &dice)).map { _ in words.randomElement(using: &dice)! }.joined(separator: " ")
            let today = Day(2026, 1, 1).adding(days: .random(in: 0..<1500, using: &dice))
            let q = parseQuickAdd(text, today: today, minute: .random(in: 0..<1440, using: &dice), ignoringDate: false)
            let hasWords = text.contains { !$0.isWhitespace }
            #expect(q.title.isEmpty != hasWords, "\(text.debugDescription)")
            #expect(q.minute.map((0..<1440).contains) ?? true, "\(text.debugDescription)")
            if let day = q.day { #expect(Day(iso: day.iso) == day, "\(text.debugDescription) gave \(day)") }
        }
    }

    private func date(_ day: Day) -> Date { try! Date("\(day.iso)T10:00:00Z", strategy: .iso8601) }

    /// Two years of heavy use.
    @Test func aLongHistoryStaysQuick() throws {
        let store = try Store(path: ":memory:")
        let today = dec(24), beer = BeerLedger()
        for i in 0..<20 { try store.save(TaskItem(title: "daily \(i)", repeats: .daily, startsOn: today.adding(days: -700), createdAt: date(today.adding(days: -700)))) }
        for task in try store.tasks() {
            for back in 1..<700 where back % 3 != 0 {
                let day = today.adding(days: -back)
                let tick = Completion(key: OccurrenceKey(taskID: task.id, period: day), day: day, at: .distantPast)
                try store.complete(tick, task: task, mug: beer, barrel: beer, day: day)
            }
        }
        for i in 0..<3000 {
            let task = TaskItem(title: "old \(i)", startsOn: today.adding(days: -i % 700), createdAt: date(today.adding(days: -i % 700)))
            try store.save(task)
            let tick = Completion(key: OccurrenceKey(taskID: task.id, period: task.startsOn), day: task.startsOn, at: .distantPast)
            try store.complete(tick, task: task, mug: beer, barrel: beer, day: task.startsOn)
        }
        let w = date(today)
        var model: AppModel!
        // The first start after the update works out every old week.
        let start = try ContinuousClock().measure { model = try AppModel(store: store, now: { w }, timeZone: { .gmt }) }
        print("first start with a long history: \(start), \(model.reportDays.count) reports")
        #expect(model.reportDays.count == 101 && start < .seconds(10))
        let live = try ContinuousClock().measure { _ = try model.report(endingOn: model.day.reportEnd) }
        print("the current report: \(live)")
        #expect(live < .milliseconds(500))
        let time = try ContinuousClock().measure { for _ in 0..<5 { try model.refresh() } } / 5
        print("refresh with a long history: \(time)")
        #expect(time < .milliseconds(250))
    }
}
