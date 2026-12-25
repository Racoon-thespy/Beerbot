import AppKit
import SwiftUI

/// Opens under him when he is clicked. Takes the keyboard, but the app in use stays in front.
@MainActor final class ListPanel: NSPanel {
    let state: ListState
    var onNewTask: () -> Void = {}
    var onSettings: () -> Void = {}
    var onVisibilityChange: (Bool) -> Void = { _ in }

    private var outsideClicks: Any?

    override var canBecomeKey: Bool { true }

    private let barrel: Clip

    init(app: AppModel, barrel: Clip) {
        self.barrel = barrel
        state = ListState(app: app)
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 500), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        level = .statusBar
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func toggle(below avatar: NSRect) {
        guard !isVisible else { return close() }
        // Built again each time, so it opens on Today with the keyboard ready.
        state.tab = .today
        contentView = NSHostingView(rootView: ListView(
            state: state,
            barrel: barrel,
            onNewTask: { [weak self] in self?.onNewTask() },
            onSettings: { [weak self] in self?.onSettings() },
            onClose: { [weak self] in self?.close() }))
        setFrameTopLeftPoint(NSPoint(x: avatar.maxX - frame.width, y: avatar.minY - 6))
        makeKeyAndOrderFront(nil)
        onVisibilityChange(true)
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    override func close() {
        guard isVisible else { return }
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        orderOut(nil)
        contentView = nil
        onVisibilityChange(false)
    }
}
