import AppKit
import Testing
@testable import Beerbot

@MainActor struct QuickAddPanelTests {
    private func field(in view: NSView) -> NSTextField? {
        (view as? NSTextField) ?? view.subviews.lazy.compactMap(field).first
    }

    /// The only way to the list without a mouse.
    @Test func downArrowOpensTheList() throws {
        let panel = QuickAddPanel(app: try World().model)
        var opened = 0
        panel.onShowList = { opened += 1 }
        panel.toggle()
        let field = try #require(field(in: panel.window!.contentView!))
        let handled = field.delegate?.control?(field, textView: NSTextView(), doCommandBy: #selector(NSResponder.moveDown(_:)))
        #expect(handled == true)
        #expect(opened == 1 && !panel.isOpen)
    }

    /// macOS can tie a hidden window to one desktop for good, so none is used twice.
    @Test func theBoxIsNewEachTimeButKeepsTheText() throws {
        let panel = QuickAddPanel(app: try World().model)
        panel.toggle(for: .week)
        let first = try #require(panel.window)
        #expect(first.isVisible && panel.isOpen)
        panel.model.text = "half a thou"
        panel.toggle()
        #expect(!first.isVisible && !panel.isOpen)
        panel.toggle()
        let second = try #require(panel.window)
        defer { panel.close() }
        #expect(second !== first && second.isVisible)
        #expect(field(in: second.contentView!)?.stringValue == "half a thou")
    }

    @Test func theListIsNewEachTimeToo() throws {
        let list = ListPanel(app: try World().model)
        var seen: [Bool] = []
        list.onVisibilityChange = { seen.append($0) }
        let him = NSRect(x: 600, y: 600, width: 340, height: 170)
        list.toggle(under: him)
        let first = try #require(list.window)
        #expect(first.isVisible && list.isOpen)
        list.toggle(under: him)
        // Clicked again before it was gone.
        list.toggle(under: him)
        let second = try #require(list.window)
        #expect(second !== first && second.isVisible && !first.isVisible)
        list.close()
        #expect(!list.isOpen && seen == [true, false, true, false])
        second.orderOut(nil)
    }

    @Test func soIsTheBubble() async throws {
        let bubble = SpeechBubble()
        let him = NSRect(x: 600, y: 600, width: 163, height: 128)
        bubble.show("One.", beside: him)
        let first = bubble.window
        bubble.show("Two.", beside: him)
        #expect(bubble.window === first)
        bubble.hide()
        bubble.show("Three.", beside: him)
        #expect(bubble.window !== first && !first.isVisible && bubble.window.isVisible)
        bubble.window.orderOut(nil)
    }

    /// The avatar and the bubble are the first kind, the list and the box for a new task the second.
    @Test func othersCannotSeeHisWindowsInACall() {
        #expect(AvatarPanel(content: NSView()).sharingType == .none)
        #expect(KeyPanel(size: CGSize(width: 10, height: 10)).sharingType == .none)
    }
}
