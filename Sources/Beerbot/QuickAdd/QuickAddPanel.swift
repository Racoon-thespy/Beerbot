import AppKit
import SwiftUI

/// The box for a new task. The app in use before gets the keyboard straight back.
@MainActor final class QuickAddPanel {
    let model: QuickAddModel
    var onShowList: () -> Void = {}
    private(set) var window: KeyPanel?

    var isOpen: Bool { window != nil }

    init(app: AppModel) { model = QuickAddModel(app: app) }

    /// A task added while Week or Month is open is for this week or this month.
    func toggle(for tab: ListState.Tab = .today) {
        guard !isOpen else { return close() }
        model.tab = tab
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main else { return }
        let window = KeyPanel(size: CGSize(width: 560, height: 120))
        window.contentView = NSHostingView(rootView: QuickAddView(
            model: model,
            showList: { [weak self] in
                self?.close()
                self?.onShowList()
            },
            close: { [weak self] in self?.close() }))
        // A click anywhere else closes it. What was typed is still there next time.
        window.onDismiss = { [weak self] in self?.close() }
        let area = screen.visibleFrame
        window.setFrameOrigin(NSPoint(x: area.midX - window.frame.width / 2, y: area.minY + area.height * 0.7))
        // The field has to be there before the window gets the keyboard.
        window.contentView?.layoutSubtreeIfNeeded()
        self.window = window
        window.makeKeyAndOrderFront(nil)
    }

    func close() {
        // Emptied first, because leaving the screen also gives up the keyboard, which closes it again.
        let closed = window
        window = nil
        closed?.orderOut(nil)
    }
}
