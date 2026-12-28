import BeerbotCore
import Carbon.HIToolbox
import Foundation
import Testing
@testable import Beerbot

@MainActor @Suite struct ExportTests {
    @Test func exportHasEveryTask() throws {
        let w = try World()
        for title in ["a", "b"] { try w.add(title) }
        try w.model.drop(w.item("b").task.id)
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try exportToFile(url, store: w.store)
        struct File: Decodable { var tasks: [TaskItem] }
        #expect(try JSONDecoder().decode(File.self, from: Data(contentsOf: url)).tasks.map(\.title) == ["a", "b"])
    }

    @Test func shortcutIsRemembered() throws {
        let w = try World()
        #expect(try Shortcut.saved(in: w.store) == .standard)
        let other = Shortcut(keyCode: UInt32(kVK_ANSI_T), modifiers: UInt32(cmdKey | shiftKey))
        try other.save(in: w.store)
        #expect(try Shortcut.saved(in: w.store) == other)
    }

    @Test func shortcutReadsLikeAMenu() {
        #expect(Shortcut.standard.label(key: "b") == "⌥B")
        let all = Shortcut(keyCode: 0, modifiers: UInt32(cmdKey | shiftKey | optionKey | controlKey))
        #expect(all.label(key: "a") == "⌃⌥⇧⌘A")
    }

    @Test func onlyInstalledCopiesOpenAtLoginByThemselves() {
        #expect(LoginItem.isInstalled(at: "/Applications/Beerbot.app", home: "/Users/me"))
        #expect(LoginItem.isInstalled(at: "/Users/me/Applications/Beerbot.app", home: "/Users/me"))
        #expect(!LoginItem.isInstalled(at: "/Users/me/Beerbot/build/Beerbot.app", home: "/Users/me"))
    }
}
