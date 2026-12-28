import AppKit
import SwiftUI

/// Takes the keyboard without bringing Beerbot to the front, so the app in use before gets it straight back.
@MainActor final class QuickAddPanel: NSPanel {
    let model: QuickAddModel
    var onShowList: () -> Void = {}

    override var canBecomeKey: Bool { true }

    init(app: AppModel) {
        model = QuickAddModel(app: app)
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 120), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        level = .statusBar
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentView = NSHostingView(rootView: QuickAddView(
            model: model,
            showList: { [weak self] in
                self?.orderOut(nil)
                self?.onShowList()
            },
            close: { [weak self] in self?.orderOut(nil) }))
    }

    /// A task added while Week or Month is open is for this week or this month.
    func toggle(for tab: ListState.Tab = .today) {
        guard !isVisible else { return orderOut(nil) }
        model.tab = tab
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main else { return }
        let area = screen.visibleFrame
        setFrameOrigin(NSPoint(x: area.midX - frame.width / 2, y: area.minY + area.height * 0.7))
        makeKeyAndOrderFront(nil)
    }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }

    /// A click anywhere else closes it. What was typed is still there next time.
    override func resignKey() {
        super.resignKey()
        orderOut(nil)
    }
}
