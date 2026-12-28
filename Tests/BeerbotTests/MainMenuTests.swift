import AppKit
import Testing
@testable import Beerbot

@MainActor struct MainMenuTests {
    /// Without a menu, macOS ignores these keys in every text box.
    @Test func editingKeysWork() {
        let items = MainMenu.make().items.flatMap { $0.submenu?.items ?? [] }
        let keys = Dictionary(uniqueKeysWithValues: items.filter { $0.action != nil }.map { ($0.keyEquivalent, $0.action!) })
        #expect(keys["x"] == #selector(NSText.cut(_:)))
        #expect(keys["c"] == #selector(NSText.copy(_:)))
        #expect(keys["v"] == #selector(NSText.paste(_:)))
        #expect(keys["a"] == #selector(NSText.selectAll(_:)))
        #expect(keys["z"] == Selector(("undo:")))
        #expect(keys["Z"] == Selector(("redo:")))
        #expect(keys["w"] == #selector(NSWindow.performClose(_:)))
        #expect(items.allSatisfy { $0.action == nil || $0.target == nil })
    }
}
