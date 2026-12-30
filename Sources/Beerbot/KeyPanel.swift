import AppKit

/// A window without a frame that takes the keyboard while the app in use stays in front.
/// Make a new one each time: macOS can tie a hidden window to one desktop, and it would never show over a full-screen app again.
final class KeyPanel: NSPanel {
    /// The keyboard went somewhere else, or Escape was pressed.
    var onDismiss: () -> Void = {}

    override var canBecomeKey: Bool { true }

    init(size: CGSize) {
        super.init(
            contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false)
        // Swift keeps it for as long as it is needed.
        isReleasedWhenClosed = false
        isOpaque = false
        backgroundColor = .clear
        level = .statusBar
        hidesOnDeactivate = false
        // Left out of shared screens and screenshots. Not every app has to respect this.
        sharingType = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    override func cancelOperation(_ sender: Any?) { onDismiss() }

    override func resignKey() {
        super.resignKey()
        onDismiss()
    }
}
