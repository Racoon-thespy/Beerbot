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
        panel.contentView?.layoutSubtreeIfNeeded()
        let field = try #require(field(in: panel.contentView!))
        let handled = field.delegate?.control?(field, textView: NSTextView(), doCommandBy: #selector(NSResponder.moveDown(_:)))
        #expect(handled == true)
        #expect(opened == 1)
    }
}
