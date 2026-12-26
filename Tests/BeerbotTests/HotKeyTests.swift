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

    @Test func blankTextIsNotSaved() throws {
        let model = QuickAddModel(app: try World().model)
        model.text = "   "
        #expect(!model.save())
    }
}
