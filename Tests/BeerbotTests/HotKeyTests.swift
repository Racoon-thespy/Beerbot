import BeerbotCore
import Carbon.HIToolbox
import Foundation
import Testing
@testable import Beerbot

@MainActor @Suite struct HotKeyTests {
    @Test func standardIsOptionB() {
        #expect(Shortcut.standard == Shortcut(keyCode: UInt32(kVK_ANSI_B), modifiers: UInt32(optionKey)))
    }

    @Test func survivesSaving() throws {
        let data = try JSONEncoder().encode(Shortcut.standard)
        #expect(try JSONDecoder().decode(Shortcut.self, from: data) == .standard)
    }

    @Test func plainKeysAreRefused() {
        for modifiers in [0, UInt32(shiftKey)] {
            #expect(throws: HotKeyError.needsModifier) {
                try HotKey().register(Shortcut(keyCode: UInt32(kVK_ANSI_B), modifiers: modifiers)) {}
            }
        }
    }

    @Test func choosingTheSameShortcutAgainIsFine() throws {
        let odd = Shortcut(keyCode: UInt32(kVK_F19), modifiers: UInt32(controlKey | optionKey | cmdKey | shiftKey))
        let hotKey = HotKey()
        try hotKey.register(odd) {}
        try hotKey.register(odd) {}
        hotKey.unregister()
    }

    @Test func chipShowsWhatWasUnderstood() {
        let add = QuickAdd(title: "report", day: dec(25), minute: 1020, repeats: .none, matchedText: "fri 5pm")
        #expect(QuickAddText.chip(add, today: dec(24), locale: Locale(identifier: "en_US")) == "Fri, Dec 25 5:00\u{202F}PM")
        #expect(QuickAddText.chip(QuickAdd(title: "gym", repeats: .daily, matchedText: "daily"), today: dec(24), locale: Locale(identifier: "en_US")) == Copy.daily)
        #expect(QuickAddText.chip(QuickAdd(title: "gym"), today: dec(24), locale: Locale(identifier: "en_US")) == nil)
    }

    @Test func addingIsRememberedAcrossRestarts() throws {
        let w = try World()
        let model = QuickAddModel(app: w.model)
        model.text = "send report fri 5pm"
        #expect(model.parsed.title == "send report")
        model.removeChip()
        #expect(model.parsed.title == "send report fri 5pm" && model.parsed.day == nil)
        model.text = "send report mon"
        #expect(model.parsed.day == dec(28))
        var saved = 0
        model.onSaved = { saved += 1 }
        #expect(model.save())
        #expect(saved == 1)
        #expect(model.text == "")
        try w.restart()
        #expect(w.model.week.isEmpty)
        #expect(w.model.month.map(\.task.title) == ["send report"])
    }

    @Test func aTaskAddedFromWeekIsForThisWeek() throws {
        let w = try World(dec(21))
        let model = QuickAddModel(app: w.model)
        model.tab = .week
        #expect(model.chip == Copy.thisWeek)
        model.text = "map the flows"
        #expect(model.save())
        #expect(w.model.today.isEmpty)
        #expect(w.model.week.map(\.task.title) == ["map the flows"])
        #expect(w.model.week.first?.task.repeats == Repeat.none)
        w.set(dec(24), 10)
        try w.model.refresh()
        #expect(w.model.today.count == 1)
    }

    @Test func aTaskAddedFromMonthIsForThisMonth() throws {
        let w = try World(dec(3))
        let model = QuickAddModel(app: w.model)
        model.tab = .month
        #expect(model.chip == Copy.thisMonth)
        model.text = "renew passport"
        #expect(model.save())
        #expect(w.model.today.isEmpty && w.model.week.isEmpty)
        #expect(w.model.month.count == 1)
    }

    @Test func typedDatesWinOverTheTab() throws {
        let model = QuickAddModel(app: try World(dec(21)).model)
        model.tab = .week
        model.text = "gym weekly"
        #expect(model.parsed.repeats == .weekly && model.parsed.day == nil)
        model.text = "send report tue"
        #expect(model.parsed.day == dec(22))
        // The first cross takes the date off, the second one the week.
        model.removeChip()
        #expect(model.chip == Copy.thisWeek && model.parsed.day == dec(24))
        model.removeChip()
        #expect(model.chip == nil && model.parsed.day == nil)
    }

    @Test func blankTextIsNotSaved() throws {
        let model = QuickAddModel(app: try World().model)
        model.text = "   "
        #expect(!model.save())
    }

    @Test func aPersonalTaskSaysSo() throws {
        let w = try World()
        let model = QuickAddModel(app: w.model)
        model.text = "gym #me"
        #expect(model.chip == Copy.personal)
        model.text = "gym mon #me"
        #expect(model.chip?.hasSuffix(Copy.personal) == true && model.chip != Copy.personal)
        // The first cross takes the date off, the second one the tag.
        model.removeChip()
        #expect(model.parsed == QuickAdd(title: "gym mon", isPersonal: true))
        model.removeChip()
        #expect(model.parsed == QuickAdd(title: "gym mon"))
        model.text = "gym #me"
        #expect(model.save())
        #expect(w.item("gym").task.isPersonal)
    }

    @Test func aTagAloneIsNotATask() throws {
        let model = QuickAddModel(app: try World().model)
        model.text = "#me"
        #expect(!model.save())
        #expect(model.text == "#me")
    }
}
