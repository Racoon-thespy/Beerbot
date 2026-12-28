import AppKit
import BeerbotCore
import SwiftUI

/// Where the panel goes, and the point in it that it grows out of.
struct ListGeometry {
    static let size = CGSize(width: 370, height: 665)
    /// Longer lists scroll.
    static let longestList = 420.0

    let frame: CGRect
    let shelfTop: Double
    let origin: UnitPoint

    init(avatar: CGRect) {
        shelfTop = avatar.minY + avatar.height * AvatarController.feet.y
        frame = CGRect(x: avatar.maxX - Self.size.width, y: shelfTop - Self.size.height, width: Self.size.width, height: Self.size.height)
        origin = UnitPoint(x: (avatar.minX + avatar.width * AvatarController.feet.x - frame.minX) / frame.width, y: 0)
    }
}

/// Opens under him when he is clicked. Takes the keyboard, but the app in use stays in front.
@MainActor final class ListPanel {
    static let closing = 0.18

    let state: ListState
    var onNewTask: () -> Void = {}
    var onSettings: () -> Void = {}
    var onVisibilityChange: (Bool) -> Void = { _ in }

    private var outsideClicks: Any?
    private(set) var isOpen = false
    private(set) var window: KeyPanel?

    init(app: AppModel) { state = ListState(app: app) }

    /// Opens on Today, or on the report that ends on `report`. With the list already open, a report turns the page.
    func toggle(under avatar: NSRect, report: Day? = nil) {
        if isOpen {
            if let report { state.openReport(report) } else { close() }
            return
        }
        isOpen = true
        // The last one may still be closing.
        window?.orderOut(nil)
        // Built again each time, so it opens on Today with the keyboard ready.
        state.tab = report == nil ? .today : .week
        if let report { state.openReport(report) } else { state.closeReport() }
        state.isOpen = false
        state.emptyLine = state.app.emptyLine()
        let place = ListGeometry(avatar: avatar)
        let window = KeyPanel(size: ListGeometry.size)
        // The paper has its own shadow. This one would outline the empty parts.
        window.hasShadow = false
        window.contentView = NSHostingView(rootView: ListView(
            state: state,
            place: place,
            onNewTask: { [weak self] in self?.onNewTask() },
            onSettings: { [weak self] in self?.onSettings() },
            onClose: { [weak self] in self?.close() }))
        window.setFrame(place.frame, display: true)
        window.makeKeyAndOrderFront(nil)
        self.window = window
        onVisibilityChange(true)
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    func close() {
        guard isOpen, let closed = window else { return }
        isOpen = false
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        state.isOpen = false
        onVisibilityChange(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.closing) { [weak self] in
            closed.orderOut(nil)
            closed.contentView = nil
            if let self, window === closed { window = nil }
        }
    }
}
