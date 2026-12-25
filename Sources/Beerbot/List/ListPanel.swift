import AppKit
import SwiftUI

/// Where the panel goes, and the point in it that it grows out of.
struct ListGeometry {
    static let size = CGSize(width: 370, height: 720)
    static let barrel = 100.0
    /// Longer lists scroll.
    static let longestList = 420.0

    let frame: CGRect
    let shelfTop: Double
    let origin: UnitPoint

    init(avatar: CGRect) {
        shelfTop = avatar.minY + avatar.height * AvatarController.feet
        // The barrel sinks a little into the shelf, as he does.
        let top = shelfTop + Self.barrel - 5
        frame = CGRect(x: avatar.maxX - Self.size.width, y: top - Self.size.height, width: Self.size.width, height: Self.size.height)
        origin = UnitPoint(x: (avatar.midX - frame.minX) / frame.width, y: (frame.maxY - shelfTop) / frame.height)
    }
}

/// Opens under him when he is clicked. Takes the keyboard, but the app in use stays in front.
@MainActor final class ListPanel: NSPanel {
    static let closing = 0.18

    let state: ListState
    var onNewTask: () -> Void = {}
    var onSettings: () -> Void = {}
    var onVisibilityChange: (Bool) -> Void = { _ in }

    private let barrel: Clip
    private var outsideClicks: Any?
    private var isOpen = false

    override var canBecomeKey: Bool { true }

    init(app: AppModel, barrel: Clip) {
        self.barrel = barrel
        state = ListState(app: app)
        super.init(
            contentRect: NSRect(origin: .zero, size: ListGeometry.size), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        // The paper has its own shadow. This one would outline the empty parts.
        hasShadow = false
        level = .statusBar
        hidesOnDeactivate = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func toggle(under avatar: NSRect) {
        guard !isOpen else { return close() }
        isOpen = true
        // Built again each time, so it opens on Today with the keyboard ready.
        state.tab = .today
        state.isOpen = false
        let place = ListGeometry(avatar: avatar)
        contentView = NSHostingView(rootView: ListView(
            state: state,
            barrel: barrel,
            place: place,
            onNewTask: { [weak self] in self?.onNewTask() },
            onSettings: { [weak self] in self?.onSettings() },
            onClose: { [weak self] in self?.close() }))
        setFrame(place.frame, display: true)
        makeKeyAndOrderFront(nil)
        onVisibilityChange(true)
        outsideClicks = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }
    }

    override func close() {
        guard isOpen else { return }
        isOpen = false
        if let outsideClicks { NSEvent.removeMonitor(outsideClicks) }
        outsideClicks = nil
        state.isOpen = false
        onVisibilityChange(false)
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.closing) { [weak self] in
            // He may have been clicked again meanwhile.
            guard let self, !isOpen else { return }
            orderOut(nil)
            contentView = nil
        }
    }
}
