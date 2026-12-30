import AppKit
import SwiftUI

/// See-through, above everything, and never takes the keyboard.
final class AvatarPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    init(content: NSView) {
        super.init(
            contentRect: content.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar
        hidesOnDeactivate = false
        // Left out of shared screens and screenshots. Not every app has to respect this.
        sharingType = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = content
    }
}

/// Reports clicks and hovering, even while another app is in front.
final class HoverView: NSView {
    var onEnter: () -> Void = {}
    var onExit: () -> Void = {}
    var onClick: () -> Void = {}

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: bounds, options: [.mouseEnteredAndExited, .activeAlways], owner: self))
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func hitTest(_ point: NSPoint) -> NSView? { frame.contains(point) ? self : nil }
    override func mouseEntered(with event: NSEvent) { onEnter() }
    override func mouseExited(with event: NSEvent) { onExit() }
    override func mouseDown(with event: NSEvent) { onClick() }

    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .button }
    override func accessibilityLabel() -> String? { Copy.avatarLabel }
    override func accessibilityPerformPress() -> Bool {
        onClick()
        return true
    }
}

enum ComeOutReason {
    case corner
    case reminder
    /// These two stay longer, because he only comes once.
    case nudge
    case report
}

/// Brings him out and puts him away again.
@MainActor final class AvatarController {
    /// Just him and his mug.
    nonisolated static let size = CGSize(width: 163, height: 128)
    /// With the barrel, while the list is open.
    nonisolated static let largeSize = CGSize(width: 340, height: 170)
    /// Where he stands in the large picture, from its bottom left. The barrel is on his left.
    nonisolated static let feet = UnitPoint(x: 0.75, y: 0.12)

    /// Told when he appears and when he is gone, so that nothing animates while hidden.
    var onVisibilityChange: (Bool) -> Void = { _ in }
    var onClick: () -> Void = {}
    /// Told as soon as he starts to leave.
    var onLeave: () -> Void = {}
    /// Keeps him out, for example while the list is open.
    var isHeld = false {
        didSet { if oldValue && !isHeld { hideSoon(after: 3) } }
    }

    /// Read out by VoiceOver.
    var levelText = "" {
        didSet { panel.contentView?.setAccessibilityValue(levelText) }
    }

    private(set) var isOut = false
    var frame: NSRect { panel.frame }
    private(set) var screen: NSScreen?

    /// Where he is once he has grown.
    var largeFrame: NSRect { place(for: Self.largeSize) }
    /// Where he ends up in the corner, even while he is still sliding in.
    var smallFrame: NSRect { place(for: Self.size) }

    private func place(for size: CGSize) -> NSRect {
        guard let screen else { return frame }
        return CornerGeometry.panelFrame(size: size, visible: screen.visibleFrame)
    }

    /// Grows for the list and shrinks after it.
    func setLarge(_ large: Bool) {
        isLarge = large
        guard isOut, let screen else { return }
        let target = CornerGeometry.panelFrame(size: currentSize, visible: screen.visibleFrame)
        // In front of the shelf he stands on.
        if large { panel.orderFrontRegardless() }
        NSAnimationContext.runAnimationGroup {
            $0.duration = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0 : 0.3
            $0.timingFunction = CAMediaTimingFunction(controlPoints: 0.2, 1.2, 0.4, 1)
            panel.animator().setFrame(target, display: true)
        }
    }

    private var isLarge = false
    private var currentSize: CGSize { isLarge ? Self.largeSize : Self.size }
    private var panel: AvatarPanel
    private var hideTimer: Timer?
    private var screenObserver: (any NSObjectProtocol)?

    init(content: NSView) {
        let view = HoverView(frame: NSRect(origin: .zero, size: Self.size))
        content.frame = view.bounds
        content.autoresizingMask = [.width, .height]
        view.addSubview(content)
        panel = AvatarPanel(content: view)
        view.onEnter = { [weak self] in self?.cancelHide() }
        view.onExit = { [weak self] in self?.hideSoon(after: 3) }
        view.onClick = { [weak self] in self?.onClick() }
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.putAway() }
        }
    }

    func comeOut(on screen: NSScreen, for reason: ComeOutReason) {
        cancelHide()
        let isMoving = !isOut || self.screen != screen
        // Off to another screen: what he said here goes with him.
        if isOut && isMoving { onLeave() }
        isOut = true
        switch reason {
        case .corner: break
        case .reminder: hideSoon(after: 6)
        case .nudge, .report: hideSoon(after: 15)
        }
        guard isMoving else { return }
        self.screen = screen
        let shown = CornerGeometry.panelFrame(size: currentSize, visible: screen.visibleFrame)
        renewPanel()
        panel.setFrame(CornerGeometry.hiddenFrame(for: shown, screens: NSScreen.screens.map(\.frame)), display: false)
        panel.alphaValue = 0
        onVisibilityChange(true)
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.35
            $0.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(shown, display: true)
            panel.animator().alphaValue = 1
        }
    }

    /// macOS can tie a hidden window to one desktop, and he would never be seen over a full-screen app again.
    /// Nothing frees such a window, but a new one is always fine.
    private func renewPanel() {
        guard let view = panel.contentView else { return }
        panel.orderOut(nil)
        panel.contentView = nil
        panel = AvatarPanel(content: view)
    }

    /// The cursor left the corner. He waits a moment in case it is on its way to him.
    func cursorLeftCorner() { hideSoon(after: 3) }

    func hide() {
        cancelHide()
        guard isOut, !isHeld else { return }
        isOut = false
        onLeave()
        let away = CornerGeometry.hiddenFrame(for: panel.frame, screens: NSScreen.screens.map(\.frame))
        NSAnimationContext.runAnimationGroup {
            $0.duration = 0.25
            panel.animator().setFrame(away, display: true)
            panel.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            MainActor.assumeIsolated {
                // He may have been called back while leaving.
                guard let self, !self.isOut else { return }
                self.putAway()
            }
        }
    }

    /// Gone at once, also used when the screens change under him.
    private func putAway() {
        cancelHide()
        isOut = false
        onLeave()
        panel.orderOut(nil)
        onVisibilityChange(false)
    }

    private func hideSoon(after seconds: Double) {
        cancelHide()
        guard isOut else { return }
        hideTimer = .scheduledTimer(withTimeInterval: seconds, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                // He stays while the cursor is on him.
                if !self.panel.frame.contains(NSEvent.mouseLocation) { self.hide() }
            }
        }
    }

    private func cancelHide() {
        hideTimer?.invalidate()
        hideTimer = nil
    }
}
